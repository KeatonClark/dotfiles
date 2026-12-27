find_mtd_num() {
	local label="$1"
	awk -F: -v lbl="\"$label\"" '$0 ~ lbl { gsub(/mtd/, "", $1); print $1; exit }' /proc/mtd
}

find_ubi_dev_for_mtd() {
	local mtd_num="$1"
	local path
	for path in /sys/class/ubi/ubi[0-9]*/mtd_num; do
		[ -e "$path" ] || continue
		if [ "$(cat "$path")" = "$mtd_num" ]; then
			basename "$(dirname "$path")"
			return 0
		fi
	done
	return 1
}

find_ubi_vol_by_name() {
	local ubi_dev="$1"
	local name="$2"
	local path
	for path in "/sys/class/ubi/${ubi_dev}_"[0-9]*/name; do
		[ -e "$path" ] || continue
		if [ "$(cat "$path")" = "$name" ]; then
			basename "$(dirname "$path")"
			return 0
		fi
	done
	return 1
}

bl2_num="$(find_mtd_num bl2)"
if [ -z "$bl2_num" ]; then
	echo "Error: MTD partition labeled \"bl2\" not found in /proc/mtd" >&2
	exit 1
fi
bl2_mtd="/dev/mtd$bl2_num"
bl2_size="$(stat -c%s "$bl2_bin")"

bl2_needs_write=0
for offset in 0x0 0x40000 0x80000 0xc0000; do
	if ! nanddump -q -s "$offset" -l "$bl2_size" "$bl2_mtd" | cmp -s - "$bl2_bin"; then
		bl2_needs_write=1
		break
	fi
done

if [ "$bl2_needs_write" -eq 1 ]; then
	echo "Updating bl2 on $bl2_mtd..."
	flash_erase "$bl2_mtd" 0 0
	for offset in 0x0 0x40000 0x80000 0xc0000; do
		nandwrite -p -s "$offset" "$bl2_mtd" "$bl2_bin"
	done
else
	echo "bl2 on $bl2_mtd is already up to date, skipping write."
fi

ubi_num="$(find_mtd_num ubi)"
if [ -z "$ubi_num" ]; then
	echo "Error: MTD partition labeled \"ubi\" not found in /proc/mtd" >&2
	exit 1
fi
ubi_mtd="/dev/mtd$ubi_num"
fip_size="$(stat -c%s "$fip_bin")"
# Reserve at least 2 MiB for fip so minor growth doesn't require recreating the volume
min_vol_size=$((2 * 1024 * 1024))
if [ "$fip_size" -gt "$min_vol_size" ]; then
	vol_size="$fip_size"
else
	vol_size="$min_vol_size"
fi

ubi_dev="$(find_ubi_dev_for_mtd "$ubi_num" || true)"
needs_reformat=0
if [ -z "$ubi_dev" ]; then
	if ! ubiattach -m "$ubi_num"; then
		needs_reformat=1
	else
		ubi_dev="$(find_ubi_dev_for_mtd "$ubi_num")"
	fi
fi

if [ "$needs_reformat" -eq 0 ] && [ -n "$ubi_dev" ]; then
	for vol_name_path in "/sys/class/ubi/${ubi_dev}_"[0-9]*/name; do
		[ -e "$vol_name_path" ] || continue
		if [ "$(cat "$vol_name_path")" != "fip" ]; then
			echo "Found extra UBI volume \"$(cat "$vol_name_path")\"; will reformat $ubi_mtd to hold only fip."
			needs_reformat=1
			break
		fi
	done
fi

if [ "$needs_reformat" -eq 1 ]; then
	echo "Formatting $ubi_mtd as UBI with only static volume \"fip\"..."
	ubidetach -m "$ubi_num" 2>/dev/null || true
	ubiformat "$ubi_mtd" -y
	ubiattach -m "$ubi_num"
	ubi_dev="$(find_ubi_dev_for_mtd "$ubi_num")"
fi

fip_vol_name="$(find_ubi_vol_by_name "$ubi_dev" fip || true)"
if [ -z "$fip_vol_name" ]; then
	echo "Creating static UBI volume \"fip\" ($vol_size bytes) on /dev/$ubi_dev..."
	ubimkvol "/dev/$ubi_dev" -N fip -t static -s "$vol_size"
	fip_vol_name="$(find_ubi_vol_by_name "$ubi_dev" fip)"
	echo "Writing fip to /dev/$fip_vol_name..."
	ubiupdatevol "/dev/$fip_vol_name" "$fip_bin"
else
	reserved_bytes="$(cat "/sys/class/ubi/$fip_vol_name/data_bytes" 2>/dev/null || echo 0)"
	if [ -r "/dev/$fip_vol_name" ] && [ "$reserved_bytes" -eq "$fip_size" ] && cmp -s "/dev/$fip_vol_name" "$fip_bin"; then
		echo "fip on /dev/$fip_vol_name is already up to date, skipping write."
	else
		vol_max="$(ubinfo "/dev/$fip_vol_name" | awk '/^Size:/ { gsub(/[^0-9]/, "", $4); print $4 }')"
		if [ -n "$vol_max" ] && [ "$fip_size" -gt "$vol_max" ]; then
			echo "Recreating static UBI volume \"fip\" ($vol_size bytes)..."
			ubirmvol "/dev/$ubi_dev" -N fip
			ubimkvol "/dev/$ubi_dev" -N fip -t static -s "$vol_size"
			fip_vol_name="$(find_ubi_vol_by_name "$ubi_dev" fip)"
		fi
		echo "Updating fip on /dev/$fip_vol_name..."
		ubiupdatevol "/dev/$fip_vol_name" "$fip_bin"
	fi
fi
echo "Done installing OpenWrt One bootloader."
