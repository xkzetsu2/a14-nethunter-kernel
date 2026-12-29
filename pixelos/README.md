# pixelos-suki

Branch a partir da `nethunter`. O workflow `kernel-pixelos.yml` faz checkout
desta branch (fonte do KernelSU/SUSFS/touch/update-binary do jj) + checkout da
base PixelOS (`s5e3830-dev/langsdorffkernel` @ `no-oc-root`), roda
`pixelos/apply.sh` para aplicar tudo sobre a base e builda com o pipeline
dele (clang r450784d, buildnoavb.sh, injecao KPM KernelPatch 0.14.0 no
boot.img, artifacts kernel-*/kernel-*-kpm/modulos/log).

Nao flashear so o boot: pacote noavb exige vbmeta desativado junto.
