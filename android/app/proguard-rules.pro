# Prevent Razorpay and related classes from being removed
-keep class com.razorpay.** { *; }
-dontwarn com.razorpay.**

# Prevent missing annotation classes
-dontwarn proguard.annotation.**
-keep class proguard.annotation.Keep
-keep class proguard.annotation.KeepClassMembers
