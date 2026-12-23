# Judges words with Windows' own Spanish spell checker (ISpellChecker, es-ES).
#   powershell -NoProfile -Command "& ([scriptblock]::Create((Get-Content -Raw tools/iq_words_es.ps1))) in.txt out.txt"
# in.txt: one word per line (UTF-8). out.txt: the ones that are Spanish words. See tools/iq_words.py.
param([string]$In, [string]$Out)
$src = @'
using System; using System.IO; using System.Text; using System.Collections.Generic; using System.Runtime.InteropServices;
[ComImport, Guid("8E018A9D-2415-4677-BF08-794EA61F94BB"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IqFactory { [return: MarshalAs(UnmanagedType.Interface)] object Langs(); [return: MarshalAs(UnmanagedType.Bool)] bool IsSupported([MarshalAs(UnmanagedType.LPWStr)] string l); [return: MarshalAs(UnmanagedType.Interface)] IqChecker Create([MarshalAs(UnmanagedType.LPWStr)] string l); }
[ComImport, Guid("B6FD0B71-E2BC-4653-8D05-F197E412770B"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IqChecker { [return: MarshalAs(UnmanagedType.LPWStr)] string Tag(); [return: MarshalAs(UnmanagedType.Interface)] IqErrors Check([MarshalAs(UnmanagedType.LPWStr)] string t); }
[ComImport, Guid("803E3BD4-2828-4410-8290-418D1D73C762"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IqErrors { [PreserveSig] int Next([MarshalAs(UnmanagedType.Interface)] out IqError e); }
[ComImport, Guid("B7C82D61-FBE8-4B47-9B27-6C0D2E0DE0A3"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IqError { uint Start(); uint Len(); }
public static class IqSpell {
  public static string Run(string inFile, string outFile) {
    var f = (IqFactory)Activator.CreateInstance(Type.GetTypeFromCLSID(new Guid("7AB36653-1796-484B-BDFA-E74F1DB7C1DC")));
    if (!f.IsSupported("es-ES")) return "Windows has no Spanish spell checker installed";
    var c = f.Create("es-ES"); var words = File.ReadAllLines(inFile, Encoding.UTF8); var good = new List<string>();
    var t = System.Diagnostics.Stopwatch.StartNew();
    for (int a = 0; a < words.Length; a += 400) {
      var sb = new StringBuilder(); var at = new Dictionary<uint, int>(); int n = Math.Min(400, words.Length - a);
      for (int i = 0; i < n; i++) { at[(uint)sb.Length] = i; sb.Append(words[a + i]).Append(' '); }
      var bad = new bool[n]; var en = c.Check(sb.ToString()); IqError e; int k;
      while (en.Next(out e) == 0) if (at.TryGetValue(e.Start(), out k)) bad[k] = true;
      for (int i = 0; i < n; i++) if (!bad[i]) good.Add(words[a + i]);
    }
    File.WriteAllLines(outFile, good.ToArray(), new UTF8Encoding(false));
    return words.Length + " words, " + good.Count + " Spanish, " + t.ElapsedMilliseconds / 1000 + " s";
  }
}
'@
if (-not ('IqSpell' -as [type])) { Add-Type -TypeDefinition $src }
[IqSpell]::Run($In, $Out)
