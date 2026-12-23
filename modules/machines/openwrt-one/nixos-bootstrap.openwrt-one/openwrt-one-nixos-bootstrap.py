import sys

import click
import pexpect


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
    child = pexpect.spawn(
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
        encoding="utf-8",
        codec_errors="replace",
        timeout=None,
    )
    child.logfile_read = sys.stdout

    try:
        child.expect(pexpect.EOF)
        child.close()
        if child.exitstatus != 0:
            raise click.ClickException(f"mtk_uartboot failed (exit {child.exitstatus})")
    except Exception:
        if child.isalive():
            child.close(force=True)
        raise


if __name__ == "__main__":
    main()
