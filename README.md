# MO2 Git Filter

Keeps generated Mod Organizer 2 and Synthesis data out of Git diffs and commits.

| File | Filter behavior |
| --- | --- |
| `ModOrganizer.ini` | Omits the `recentDirectories`, `Widgets`, `Servers`, `Geometry`, and `CompletedWindowTutorials` sections. |
| `mods/*/meta.ini` | Omits the Nexus timestamps `lastNexusQuery`, `lastNexusUpdate`, and `nexusLastModified`, and the cached description `nexusDescription`, from `[General]`. |
| Synthesis `PipelineSettings.json` | Sets each patcher's `LastSuccessfulRun` to `null`. |

Restoring a file from Git discards the filtered values, including the snapshots Synthesis uses for **Set to last successful run**.

## Setup

Assign filters in `.gitattributes`:

```gitattributes
/ModOrganizer.ini filter=mo2-config
/mods/*/meta.ini filter=mo2-meta
/tools/Synthesis/PipelineSettings.json filter=synthesis-pipeline
```

Register the selected filters:

```sh
git config filter.mo2-config.process "mo2-git-filter.exe config"
git config filter.mo2-config.required true
git config filter.mo2-meta.process "mo2-git-filter.exe meta"
git config filter.mo2-meta.required true
git config filter.synthesis-pipeline.process "mo2-git-filter.exe synthesis"
git config filter.synthesis-pipeline.required true
```
