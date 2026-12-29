#!/bin/bash
# Aplica tudo do kernel do jj (branch nethunter) sobre a base PixelOS
# (langsdorffkernel no-oc-root). Uso: apply.sh <dir-jj> <dir-base>
set -euo pipefail
JJ="$(cd "$1" && pwd)"; BASE="$(cd "$2" && pwd)"; HERE="$(cd "$(dirname "$0")" && pwd)"

# KernelSU/SukiSU inteiro + symlink do driver
cp -a "$JJ/KernelSU" "$BASE/"
ln -sfn ../KernelSU/kernel "$BASE/drivers/kernelsu"
grep -q kernelsu "$BASE/drivers/Kconfig" || python3 - "$BASE" <<'PY'
import pathlib,sys
p=pathlib.Path(sys.argv[1])/'drivers/Kconfig'; t=p.read_text()
i=t.rfind('endmenu'); p.write_text(t[:i]+'source "drivers/kernelsu/Kconfig"\n\n'+t[i:])
PY
grep -q kernelsu "$BASE/drivers/Makefile" || echo 'obj-$(CONFIG_KSU) += kernelsu/' >> "$BASE/drivers/Makefile"

# SEM SUSFS (decisao do jj 2026-12-29: era o que mais causava reboot).
# So os hooks manuais minimos do KSU (execve/faccessat/read/reboot/input),
# re-guardados por CONFIG_KSU e sem logica susfs: ksu-hooks.patch.
# Sem eles o SukiSU builtin nao dispara ksud/sucompat/supercall.
(cd "$BASE" && git apply "$HERE/ksu-hooks.patch")

# Touch ili9881x (game_mode+glove on, dead zone off)
cp "$JJ/drivers/input/touchscreen/ilitek/ili9881x/ili9881x_spi.c" \
   "$BASE/drivers/input/touchscreen/ilitek/ili9881x/ili9881x_spi.c"

# Perfil de overclock: pixelos/profile.txt (cpu | tudo | nenhum)
PROFILE="$(tr -d ' \t\r\n' < "$HERE/profile.txt" 2>/dev/null || echo nenhum)"
echo "perfil OC: $PROFILE"
case "$PROFILE" in
  cpu)  (cd "$BASE" && git apply "$HERE/oc-cpu.patch" "$HERE/oc-hacks-cpu.patch") ;;
  tudo) (cd "$BASE" && git apply "$HERE/oc-tudo.patch" "$HERE/oc-hacks-cpu.patch" "$HERE/oc-hacks-gpu.patch")
        # tspfilter: descarta dedo fantasma do slot MT 9 (logica do daemon do jj)
        (cd "$BASE" && git apply "$HERE/tspfilter.patch") ;;
  nenhum|"") ;;
  *) echo "profile.txt invalido: $PROFILE (use cpu|tudo|nenhum)" >&2; exit 1 ;;
esac

# Config fragment sobre o defconfig da base (nao sobrescreve a base)
for d in a14noavb_defconfig a14noavbp_defconfig; do
  grep '^CONFIG_' "$HERE/config-fragment.txt" >> "$BASE/arch/arm64/configs/$d"
  # Perfil tudo: KPM de volta (injecao KernelPatch no workflow)
  if [ "$PROFILE" = "tudo" ]; then
    sed -i 's/^CONFIG_KPM=n$/CONFIG_KPM=y/' "$BASE/arch/arm64/configs/$d"
  fi
done

# Build: scripts da BASE (os_version/os_patch novos) + ajustes do jj
# (python3, export de modulos extras, zip brotli .br, update-commands/binary dele)
for s in buildnoavb.sh buildnoavbp.sh; do
  f="$BASE/kernel_build/$s"
  sed -i 's/python2 /python3 /' "$f"
  python3 - "$f" <<'PY'
import pathlib,sys
p=pathlib.Path(sys.argv[1]); t=p.read_text()
old='zip -r9 -q "$OUT_KERNELZIP" META-INF boot.img vendor_boot.img vbmeta.img'
new=('mkdir -p "$(pwd)/dist-modules"\n'
     'cp -r "$MODULES_OUTDIR/lib/modules/." "$(pwd)/dist-modules/" || true\n'
     'brotli --quality=6 -c boot.img > boot.br\n'
     'brotli --quality=6 -c vendor_boot.img > vendor_boot.br\n'
     'brotli --quality=6 -c vbmeta.img > vbmeta.br\n'
     'zip -r9 -q "$OUT_KERNELZIP" META-INF boot.br vendor_boot.br vbmeta.br\n'
     'rm -f boot.br vendor_boot.br vbmeta.br')
assert old in t, p
p.write_text(t.replace(old,new))
PY
done
cp "$JJ/kernel_build/zip/META-INF/com/google/android/update-commands" \
   "$JJ/kernel_build/zip/META-INF/com/google/android/update-binary" \
   "$BASE/kernel_build/zip/META-INF/com/google/android/"
echo "apply.sh OK"
