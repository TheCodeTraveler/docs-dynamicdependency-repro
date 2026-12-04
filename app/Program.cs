using System.Diagnostics.CodeAnalysis;

Console.WriteLine(InnerTypeHolder.DescribeInnerType());

static class InnerTypeHolder
{
    // A static field (not a const) so the trimmer cannot see the name and keep the type on its own.
    static string reflectionName = "ReproLib.Outer+Inner";

#if SEPARATOR_PLUS
    const string dynamicDependencyName = "ReproLib.Outer+Inner";
#else
    const string dynamicDependencyName = "ReproLib.Outer.Inner";
#endif

    [DynamicDependency(DynamicallyAccessedMemberTypes.PublicConstructors, dynamicDependencyName, "Lib")]
    [UnconditionalSuppressMessage("Trimming", "IL2026", Justification = "The DynamicDependency above is what this repro tests.")]
    [UnconditionalSuppressMessage("Trimming", "IL2075", Justification = "The DynamicDependency above is what this repro tests.")]
    public static string DescribeInnerType()
    {
        var innerType = typeof(ReproLib.Outer).Assembly.GetType(reflectionName);
        return innerType is null
            ? $"DynamicDependency '{dynamicDependencyName}': Inner was trimmed"
            : $"DynamicDependency '{dynamicDependencyName}': Inner kept, {innerType.GetConstructors().Length} public ctor(s)";
    }
}
