# modelix.mps-vnc-baseimage
Docker image that runs MPS and makes the UI available to the browser.
It is based on [jlesage/baseimage-gui](https://github.com/jlesage/docker-baseimage-gui), which provides the X server, the
VNC server and the web UI on port 5800.

Images are published as `modelix/mps-vnc-baseimage:<image version>-mps<MPS version>` for `linux/amd64` and `linux/arm64`,
once with the full MPS version (e.g. `2026.2.1`) and once with the major version (e.g. `2026.2`).

# API
These are the files and folders that are considered to be the public API of this image. 

| File/Folder           | Description                                                                                                                                                                                                                    |
|-----------------------|--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| `/mps-plugins`        | MPS plugins can be copied into this directory in any shape. ZIP-files are extracted. Subfolders are searched for plugins and copied to the correct plugin folder of MPS. Call `/install-plugins.sh` after filling this folder. |
| `/install-plugins.sh` | See above                                                                                                                                                                                                                      |
| `/mps-languages`      | This path is configured as a global library in MPS. Copy any MPS modules into this folder to load them in addition to the projects.                                                                                            |
| `/mps`                | MPS home directory. MPS runs on the JBR in `/mps/jbr` that is bundled with it.                                                                                                                                                 |
| `/mps-config`         | Configuration files of MPS. They are usually create automatically after the first start, but pre-configuring MPS improves the user experience.                                                                                 |
| `/mps-user-home`      | Home directory of the user used to run MPS.                                                                                                                                                                                    |
| `/mps-projects`       | All sub-folders are opened as MPS projects automatically at startup. It already contains an empty default project that can be deleted when an actual project is provided.                                                      |
| `/run-indexer.sh`     | Runs MPS in headless mode on all MPS projects and initializes the indexes.                                                                                                                                                     |
| `java`, `mvn`, `ant`  | JBR 25 (`JAVA_HOME=/opt/jbr`), Maven and Ant for other tools running in the container.                                                                                                                                         |

# Environment Variables

| Variable               | Description                                            |
|------------------------|--------------------------------------------------------|
| PRE_STARTUP_SCRIPT_URL | Download and run this shell script before starting MPS |

The [environment variables of the base image](https://github.com/jlesage/docker-baseimage-gui#environment-variables) are
supported as well.

# Building and Testing

```shell
docker buildx build --load --build-arg MPS_VERSION=2026.2.1 -t mps-vnc-baseimage:test src
test/smoke-test.sh mps-vnc-baseimage:test screenshot.png
```

The smoke test checks the content of the image, starts a container and waits until MPS opened the default project.

# Publishing

The MPS versions are listed in [mps-versions.txt](mps-versions.txt).
Every push and pull request builds and tests an image for each of them.

Commit messages follow [Conventional Commits](https://www.conventionalcommits.org).
[release-please](https://github.com/googleapis/release-please) derives the next version and the changelog from them and
keeps a release pull request up to date. Merging it creates the release and publishes the images with its version.
Pushing a git tag manually also publishes the images with the tag as the image version.

[Renovate](https://docs.renovatebot.com) updates the base image, the JBR, Maven, Ant, the GitHub Actions and the bugfix
releases of the MPS versions. Updates of what ends up in the image are `fix(deps)` commits and lead to a release.
