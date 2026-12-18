# The Central Copy is a fallback for Seats, not their source

The Central Copy exists so that a machine has one update point for its Shared
Scripts. Still, Seats keep their own rcm links in `~/.local/bin`, and those come
first on `PATH`, so for a Seat the Central Copy is only a fallback. Each Seat
goes on updating its Scripts through its own clone. The one update point
therefore serves the accounts that are not Seats. Seats keep working on their
own checkout, including unmerged Scripts, without waiting for the maintainer.

## Considered Options

- **Seats use the Central Copy too.** On a machine with a Central Copy, rcm
  would stop linking root-tier and profile-tier Scripts. This would give one
  update point for every account. It was rejected because a Seat's Scripts
  would then change only when the maintainer pulls, and could never run ahead
  of `master`.
- **Central Copy only for accounts that are not Seats.** There would be no PATH
  entry for Seats at all. That makes the copy invisible on a Seat, so the copy
  could not be a fallback. The fallback costs nothing, because the Seat's links
  win.

## Consequences

- Every Shared Script is a Duplicate on a Seat. `path-dupes` treats the Central
  Copy as its own Provider. A Seat link winning over it is by design and not a
  finding, so this does not need an Accepted entry for each Script.
- Nobody should "fix" this by removing the Seat links: the per-Seat clone is
  the point.
