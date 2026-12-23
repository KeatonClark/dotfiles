import ipaddress
import os
import sys
import termios
import time
import tty

import click
import pexpect
from pexpect.fdpexpect import fdspawn


def parse_ipv4_cidr(value: str) -> ipaddress.IPv4Interface:
    if "/" not in value:
        raise click.BadParameter("must be in x.x.x.x/x CIDR format")
    try:
        return ipaddress.IPv4Interface(value)
    except ValueError as exc:
        raise click.BadParameter(f"invalid IPv4 CIDR address: {exc}") from exc


def run_cmd(cmd: str, args: list[str], timeout: float | None = None) -> int:
    child = pexpect.spawn(
        cmd,
        args,
        encoding="utf-8",
        codec_errors="replace",
        timeout=timeout,
    )
    child.logfile_read = sys.stdout
    try:
        child.expect(pexpect.EOF)
        child.close()
        return child.exitstatus if child.exitstatus is not None else -1
    except Exception:
        if child.isalive():
            child.close(force=True)
        raise


def open_serial(serial_port: str, baud: int = termios.B115200) -> fdspawn:
    fd = os.open(serial_port, os.O_RDWR | os.O_NOCTTY)
    attrs = termios.tcgetattr(fd)
    tty.setraw(fd)
    attrs[4] = attrs[5] = baud
    termios.tcsetattr(fd, termios.TCSANOW, attrs)
    serial = fdspawn(
        fd,
        encoding="utf-8",
        codec_errors="replace",
        timeout=60,
    )
    serial.logfile_read = sys.stdout
    return serial


def wait_for_ssh(ip: str, attempts: int = 10, delay: float = 2.0) -> None:
    click.echo(f"\n[7/7] Checking SSH connectivity to root@{ip}...")
    ssh_args = [
        "-o",
        "StrictHostKeyChecking=no",
        "-o",
        "UserKnownHostsFile=/dev/null",
        "-o",
        "BatchMode=yes",
        "-o",
        "ConnectTimeout=5",
        f"root@{ip}",
        "true",
    ]
    for attempt in range(1, attempts + 1):
        rc = run_cmd("ssh", ssh_args, timeout=15)
        if rc == 0:
            click.echo(f"\nSSH is ready at root@{ip}!")
            return
        if attempt < attempts:
            click.echo(
                f"\nSSH attempt {attempt}/{attempts} failed (exit {rc}), retrying..."
            )
            time.sleep(delay)
    raise click.ClickException(
        f"SSH check failed for root@{ip} after {attempts} attempts"
    )


@click.command()
@click.option(
    "--nixos-bootstrap-bl2", type=click.Path(exists=True, file_okay=True), required=True
)
@click.option(
    "--nixos-bootstrap-fip",
    type=click.Path(exists=True, file_okay=True),
    required=True,
)
@click.option(
    "--nixos-bootstrap-fit",
    type=click.Path(exists=True, file_okay=True),
    required=True,
)
@click.argument(
    "serial-port", type=click.Path(exists=True, file_okay=True), required=True
)
@click.argument("ip-address", required=True)
def main(
    nixos_bootstrap_bl2,
    nixos_bootstrap_fip,
    nixos_bootstrap_fit,
    serial_port,
    ip_address,
):
    iface = parse_ipv4_cidr(ip_address)
    ip = str(iface.ip)
    netmask = str(iface.netmask)

    click.echo("[1/7] Running mtk_uartboot...")
    rc = run_cmd(
        "mtk_uartboot",
        [
            "--aarch64",
            "--brom-load-baudrate",
            "115200",
            "--bl2-load-baudrate",
            "115200",
            "--payload",
            nixos_bootstrap_bl2,
            "--fip",
            nixos_bootstrap_fip,
            "--serial",
            serial_port,
        ],
        timeout=None,
    )
    if rc != 0:
        raise click.ClickException(f"mtk_uartboot failed (exit {rc})")

    serial = open_serial(serial_port)
    try:
        click.echo("\n[2/7] Waiting for U-Boot IP address prompt...")
        serial.expect("Enter IP address:", timeout=60)
        serial.sendline(ip)

        click.echo(f"\n[3/7] Waiting for U-Boot netmask prompt (sent IP {ip})...")
        serial.expect("Enter netmask:", timeout=30)
        serial.sendline(netmask)

        click.echo(
            f"\n[4/7] Waiting for TFTP server on {ip} (sent netmask {netmask})..."
        )
        serial.expect("Waiting for FIT image over TFTP", timeout=30)
    finally:
        serial.close()

    remote_name = os.path.basename(nixos_bootstrap_fit)
    click.echo(f"\n[5/7] Uploading {nixos_bootstrap_fit} to {ip} via busybox tftp...")
    rc = run_cmd(
        "busybox",
        ["tftp", "-p", "-l", nixos_bootstrap_fit, "-r", remote_name, ip],
        timeout=None,
    )
    if rc != 0:
        raise click.ClickException(f"busybox tftp upload failed (exit {rc})")

    serial = open_serial(serial_port)
    try:
        click.echo("\n[6/7] Waiting for NixOS to boot...")
        serial.expect(
            ["<<< Welcome to NixOS", r"\[root@openwrt-one-bootstrap:~\]#"],
            timeout=180,
        )
    finally:
        serial.close()

    wait_for_ssh(ip)


if __name__ == "__main__":
    main()
