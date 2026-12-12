# Export a local, executable reproduction bundle

Bundles contain original and perturbed data and fitted objects. Store
them with the same access controls as the source data. No upload takes
place.

## Usage

``` r
export_bundle(result, directory, lockfile = FALSE)
```

## Arguments

- result:

  An [`attack()`](https://msaule.dev/falsifyr/reference/attack.md)
  result.

- directory:

  New or empty destination directory.

- lockfile:

  Whether to record loaded dependency namespaces using optional renv.
  All transitive dependencies, including build-only dependencies, must
  be installed. Retain the falsifyr build separately; the replay script
  checks its version rather than recording a different installed copy.

## Value

The destination path, invisibly.
