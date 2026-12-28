import ipaddress
import os
import socket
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


def run_cmd(
    cmd: str,
    args: list[str],
    timeout: float | None = None,
    echo: bool = True,
    env: dict[str, str] | None = None,
) -> int:
    child = pexpect.spawn(
        cmd,
        args,
        encoding="utf-8",
        codec_errors="replace",
        timeout=timeout,
        env=env,
    )
    if echo:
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
    return fdspawn(
        fd,
        encoding="utf-8",
        codec_errors="replace",
        timeout=60,
    )


def wait_for_ssh(ip: str, timeout: float = 180.0, delay: float = 2.0) -> None:
    deadline = time.monotonic() + timeout
    attempt = 0
    while time.monotonic() < deadline:
        attempt += 1
        try:
            with socket.create_connection((ip, 22), timeout=5):
                click.echo(f"SSH is ready at root@{ip}!")
                return
        except OSError as exc:
            click.echo(f"  attempt {attempt}: not ready yet ({exc}), retrying...")
        time.sleep(delay)
    raise click.ClickException(
        f"SSH did not become ready at {ip}:22 within {int(timeout)}s"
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
@click.option(
    "--disko-script",
    type=click.Path(exists=True, file_okay=True),
    required=True,
)
@click.option(
    "--nixos-system",
    type=click.Path(exists=True, file_okay=False),
    required=True,
)
@click.option(
    "--install-bootloader",
    type=click.Path(exists=True, file_okay=False),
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
    disko_script,
    nixos_system,
    install_bootloader,
    serial_port,
    ip_address,
):
    iface = parse_ipv4_cidr(ip_address)
    ip = str(iface.ip)
    netmask = str(iface.netmask)

    click.echo("[1/8] Running mtk_uartboot...")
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
        click.echo("[2/8] Waiting for U-Boot IP address prompt...")
        serial.expect("Enter IP address:", timeout=60)
        serial.sendline(ip)

        click.echo(f"[3/8] Waiting for U-Boot netmask prompt (sent IP {ip})...")
        serial.expect("Enter netmask:", timeout=30)
        serial.sendline(netmask)

        click.echo(f"[4/8] Waiting for TFTP server on {ip} (sent netmask {netmask})...")
        serial.expect("Waiting for FIT image over TFTP", timeout=30)
    finally:
        serial.close()

    remote_name = os.path.basename(nixos_bootstrap_fit)
    click.echo(f"[5/8] Uploading {nixos_bootstrap_fit} to {ip} via busybox tftp...")
    rc = run_cmd(
        "busybox",
        ["tftp", "-p", "-l", nixos_bootstrap_fit, "-r", remote_name, ip],
        timeout=None,
    )
    if rc != 0:
        raise click.ClickException(f"busybox tftp upload failed (exit {rc})")

    timeout = 180
    click.echo(f"[6/8] Waiting for SSH at {ip}:22 (up to {int(timeout)}s)...")
    wait_for_ssh(ip, timeout)

    click.echo(f"[7/8] Running nixos-anywhere on root@{ip}...")
    env = os.environ.copy()
    env["SSHPASS"] = "bootstrap"
    rc = run_cmd(
        "nixos-anywhere",
        [
            "--store-paths",
            disko_script,
            nixos_system,
            "--phases",
            "disko,install",
            "--env-password",
            "--build-on",
            "local",
            f"root@{ip}",
        ],
        timeout=None,
        env=env,
    )
    if rc != 0:
        raise click.ClickException(f"nixos-anywhere failed (exit {rc})")

    click.echo(
        f"[8/8] Copying and running openwrt-one-install-bootloader on root@{ip}..."
    )
    ssh_opts = ["-o", "StrictHostKeyChecking=no", "-o", "UserKnownHostsFile=/dev/null"]
    copy_env = env.copy()
    copy_env["NIX_SSHOPTS"] = " ".join(ssh_opts)
    rc = run_cmd(
        "sshpass",
        ["-e", "nix-copy-closure", "--to", f"root@{ip}", install_bootloader],
        timeout=None,
        env=copy_env,
    )
    if rc != 0:
        raise click.ClickException(f"nix-copy-closure failed (exit {rc})")

    bootloader_bin = os.path.join(
        install_bootloader, "bin", "openwrt-one-install-bootloader"
    )
    rc = run_cmd(
        "sshpass",
        ["-e", "ssh", *ssh_opts, f"root@{ip}", bootloader_bin],
        timeout=None,
        env=env,
    )
    if rc != 0:
        raise click.ClickException(f"openwrt-one-install-bootloader failed (exit {rc})")


if __name__ == "__main__":
    main()
