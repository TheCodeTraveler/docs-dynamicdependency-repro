namespace ReproLib;

public static class Outer
{
    internal sealed class Inner
    {
        public Inner(string key) => Key = key;

        public string Key { get; }
    }
}
