fn main() {
    // VERSIONINFO metadata for the Windows exe, mirroring app/windows/runner/Runner.rc.
    // Code signing expects ProductName/ProductVersion on all signed binaries.
    if std::env::var_os("CARGO_CFG_WINDOWS").is_some() {
        let mut res = winresource::WindowsResource::new();
        res.set("ProductName", "Quick Sender");
        res.set("FileDescription", "Quick Sender CLI");
        res.set("CompanyName", "AgneaX");
        res.set("OriginalFilename", "quick_sender-cli.exe");
        res.set("InternalName", "quick_sender-cli");
        res.set("LegalCopyright", "Copyright (C) 2026 AgneaX");
        // FileVersion/ProductVersion are derived from CARGO_PKG_VERSION automatically.
        res.compile().expect("failed to compile Windows resources");
    }
}
