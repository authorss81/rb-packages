# ai_kmeans

Pure Redblue K-Means clustering and centroid assignment. Points are non-empty
lists of numbers; a data set is a non-empty list of equally sized points.

## Functions

| Function | Description |
| --- | --- |
| `euclidean_dist(a, b)` | L2 distance between two equal-length vectors. |
| `assign_cluster(point, centroids)` | Index of the nearest centroid (ties pick the lowest index). |
| `assign_cluster_reversed(centroids, point)` | Explicit reversed-argument form of `assign_cluster`. |
| `assign_clusters(points, centroids)` | Nearest-centroid index for every point. |
| `compute_centroids(points, assignments, k)` | Mean vector for each of `k` clusters. Optional fourth argument supplies previous centroids so empty clusters remain stable; a supplied previous list must contain exactly `k` vectors. |
| `inertia(points, centroids, assignments)` | Sum of squared distances from each point to its assigned centroid. Assignments may be omitted to auto-assign. |
| `kmeans_fit(points, k, options)` | Fit `k` clusters and return `{k, centroids, cluster_centers, assignments, labels, inertia, iterations, converged}`. |
| `predict(point, model)` | Assign a point using a fitted model record or a centroid list. |
| `silhouette_nearest(point, centroids)` | Distance to the nearest centroid other than the point's own nearest centroid. Requires at least two centroids. |

`kmeans_fit` accepts an options record with `max_iterations` (default `100`),
`tolerance` (default `0.0001`), `init` (`"farthest"`, `"first"`, `"kmeans++"`,
`"kmeanspp"`, `"random"`, `"auto"`, or a centroid list), and
`centroids`/`initial_centroids` to seed explicitly. `"kmeans++"` uses
deterministic seeded D² sampling, `"random"` uses deterministic seeded uniform
sampling, and `"auto"` is an alias for the default `"farthest"` seeding. The
default seeding is deterministic farthest-first, so repeated runs on the same
input produce the same model.

## Example

```redblue
import ai_kmeans to K

set points to [[0, 0], [0, 1], [10, 10], [10, 11]]
set model to K.kmeans_fit(points, 2)
say model.inertia
say K.assign_cluster([9, 9], model.centroids)
```

## Validation

Empty vectors, ragged point lists, non-numeric coordinates, invalid `k`
values, malformed assignments, and negative limits fail through Redblue's
normal `try`/`catch` path.

## Attribution

K-Means semantics and convergence conventions follow scikit-learn `KMeans`
(BSD-3-Clause, https://scikit-learn.org) and NumPy `linalg.norm`
(BSD-3-Clause, https://numpy.org).
