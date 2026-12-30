// Minimal stubs replacing NuGet-only dependencies (texture conversion is not used by VHRAccess tools)
using System;
using System.IO;
namespace PropertyChanged {
  [AttributeUsage(AttributeTargets.All)] public class AddINotifyPropertyChangedInterfaceAttribute : Attribute {}
  [AttributeUsage(AttributeTargets.All)] public class DoNotNotifyAttribute : Attribute {}
  [AttributeUsage(AttributeTargets.All)] public class DoNotCheckEqualityAttribute : Attribute {}
  [AttributeUsage(AttributeTargets.All)] public class AlsoNotifyForAttribute : Attribute { public AlsoNotifyForAttribute(params string[] s){} }
  [AttributeUsage(AttributeTargets.All)] public class DependsOnAttribute : Attribute { public DependsOnAttribute(params string[] s){} }
  [AttributeUsage(AttributeTargets.All)] public class SuppressPropertyChangedWarningsAttribute : Attribute {}
}
