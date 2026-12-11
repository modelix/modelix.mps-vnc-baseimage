# Changelog

## [1.0.0](https://github.com/modelix/modelix.mps-vnc-baseimage/compare/0.9.4...1.0.0) (2026-12-11)


### ⚠ BREAKING CHANGES

* there are no images for MPS 2024.1, 2024.3, 2025.2 and 2025.3 anymore.
* java on the PATH is JBR 25 instead of OpenJDK 17, xterm isn't installed anymore and the build argument MPS_VERSION is required.

### Features

* build on Debian 13 with JBR 25 and support MPS 2024.1 to 2026.2 ([7f5efcf](https://github.com/modelix/modelix.mps-vnc-baseimage/commit/7f5efcfb0bff0b872132bcbd69a04dd1b7b5b353))
* build only MPS 2025.1, 2026.1 and 2026.2 ([4a3f8a8](https://github.com/modelix/modelix.mps-vnc-baseimage/commit/4a3f8a8c9fed7804d2b5e36eb37e5436abdc86aa))


### Bug Fixes

* aborted browser connections locked out all VNC users ([4f94216](https://github.com/modelix/modelix.mps-vnc-baseimage/commit/4f942166657dc9b3993ceee370f3e04eb94af799))
* **deps:** update Maven to 3.10.3 ([40837c7](https://github.com/modelix/modelix.mps-vnc-baseimage/commit/40837c7290366ba0512a1b3054a1b3d8feea67ec))
