from pathlib import Path
p=Path('/mnt/o/agent-tmp/plyra-mobile/tools/mobile/preview.py')
s=p.read_text()
start=s.index('def native(')
end=s.index('def linux_apps(')
new='''def native(tmp, out, args, godot, apple, arch):
    """Use prebuilt ARM64 AetherLang extensions (aethc on device, zig cross-link)."""
    prebuilt = Path("/data/plyra-mobile/build/quantum-native")
    dest = out / "native"
    dest.mkdir()
    field = APP / "native/field"
    shutil.copy2(prebuilt / "libplyra_veil.so", dest / "libplyra_veil.so")
    shutil.copyfile(field / "plyra_veil.gdextension.in", dest / "plyra_veil.gdextension")
    shutil.copyfile(field / "AetherLang-LICENSE", dest / "AetherLang-LICENSE")
    flags = ["--plyra-veil=" + sha(dest / "libplyra_veil.so")]
    src = ROOT / "third_party/aether-veil"
    shutil.copy2(prebuilt / "libaether_veil.so", dest / "libaether_veil.so")
    desc = dest / "aether_veil.gdextension"
    shutil.copyfile(src / "plyra/aether_veil.gdextension.in", desc)
    shutil.copyfile(src / "LICENSE", dest / "AetherVeil-LICENSE")
    source = (APP / "scripts/aether/veil.gd").read_text()
    for file in (desc, dest / "libaether_veil.dylib", dest / "libaether_veil.so"):
        token = "@" + file.name + "@"
        if source.count(token) != 1:
            raise SystemExit("Unexpected Aether Veil digest template")
        source = source.replace(token, sha(file) if file.exists() else "")
    (tmp / "veil.gd").write_text(source)
    return flags


'''
s=s[:start]+new+s[end:]
Path('/mnt/o/agent-tmp/p60-touch-work/plyra-quantum/preview_quantum.py').write_text(s)
print('wrote preview_quantum.py', len(s))
