# MEME DELIVERY: INDIA

Mobile-first 3D Indian motorcycle delivery game built with **Godot 4.3 (Mobile Renderer)** and automated **GitHub Actions Android APK builds**.

## Automatic Android APK Builds
Every push to `main` (or tapping **Actions -> Build Android APK (Godot 4.3) -> Run workflow**) automatically:
1. Validates all project files, autoload order, scenes, and JSON packs.
2. Runs Godot 4.3 headless unit tests.
3. Compiles and signs `MemeDeliveryIndia-debug.apk`.
4. Uploads the APK and logs under **Artifacts** for direct Android download.
