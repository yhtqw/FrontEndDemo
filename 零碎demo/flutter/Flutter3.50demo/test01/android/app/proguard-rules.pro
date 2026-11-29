# JNI 按类名和方法签名查找这些公开 API。
-keep class com.google.mlkit.vision.barcode.BarcodeScanning { public *; }
-keep interface com.google.mlkit.vision.barcode.BarcodeScanner { public *; }
-keep class com.google.mlkit.vision.barcode.BarcodeScannerOptions** { public *; }
-keep class com.google.mlkit.vision.barcode.common.Barcode { public *; }
-keep class com.google.mlkit.vision.common.InputImage { public *; }
-keep class com.google.android.gms.tasks.Task { public *; }
-keep interface com.google.android.gms.tasks.OnCompleteListener { public *; }

# 组件通过 Manifest 中的类名反射创建，保留无参构造函数。
-keep class * implements com.google.firebase.components.ComponentRegistrar {
    public <init>();
    public java.util.List getComponents();
}
