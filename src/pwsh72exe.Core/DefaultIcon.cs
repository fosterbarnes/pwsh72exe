namespace pwsh72exe.Core;

// The app icon, embedded so generated EXEs and shortcuts have one when none is chosen.
public static class DefaultIcon
{
    private const string _RESOURCE_NAME = "pwsh72exe.icon.ico";

    public static void WriteTo(string path)
    {
        using var icon = typeof(DefaultIcon).Assembly.GetManifestResourceStream(_RESOURCE_NAME)
            ?? throw new InvalidOperationException("The default icon is missing from the app.");
        using var file = File.Create(path);
        icon.CopyTo(file);
    }

    // Shortcuts reference their icon by path, so it needs a permanent location.
    public static string InstalledPath()
    {
        var path = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "pwsh72exe",
            "icon.ico");
        if (File.Exists(path)) return path;

        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        WriteTo(path);
        return path;
    }
}
