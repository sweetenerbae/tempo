# Acceptance criteria

- Record offline, close and reopen the same store. The attempt and queued work survive. An acknowledged batch no longer needs retransmission.
- Send one batch twice, then deliver conflicting payloads for a single ID in opposite orders. Both devices converge on one identical result.
- Add attempts concurrently on the two devices. The merged count equals the number of unique IDs, including simultaneous solves of the same puzzle.
- Clear known events, then deliver the original payloads and stale acknowledgements. Deleted events remain absent. A distinct unseen attempt survives.
- Corrupt or unsupported packets cannot mutate stored history. A demo run has no effect on a connected device.
- On a paired watch and phone, disable connectivity, solve independently, restore connectivity and reopen. Verify matching daily counts and history once transfers complete. Repeat after terminating one app during transfer.
- A successful merge acknowledges even a local retry already removed on the peer. Keep failed writes queued and retain pending data if clearing the store fails.
