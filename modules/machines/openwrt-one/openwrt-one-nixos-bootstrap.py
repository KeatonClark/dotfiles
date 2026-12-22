import click
import pexpect
import sys


@click.command()
@click.option(
    "--nixos-bootstrap-bl2", type=click.Path(exists=True, file_okay=True), required=True
)
@click.option(
    "--nixos-bootstrap-fip", type=click.Path(exists=True, file_okay=True), required=True
)
@click.option(
    "--serial-port", type=click.Path(exists=True, file_okay=True), required=True
)
def main(nixos_bootstrap_bl2, nixos_bootstrap_fip, serial_port):
    child = pexpect.spawn(
        "mtk_uartboot",
        [
            "--aarch64",
            "--brom-load-baudrate", "115200",
            "--bl2-load-baudrate", "115200",
            "--payload", nixos_bootstrap_bl2,
            "--fip", nixos_bootstrap_fip,
            "--serial", serial_port
        ],
    )
    child.logfile = sys.stdout

    try:
        while True:
            pass
    except Exception:
        if child.isalive():
            child.close(force=True)
        raise

if __name__ == "__main__":
    main()
