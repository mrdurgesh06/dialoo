/** Share overlapping reads while their owner stays current. Closed scopes discard late results. */
export function scopedRead(load, { current = () => true, apply, fail } = {}) {
  let closed = false;
  let pending;
  const controller = new AbortController();
  const active = () => !closed && current();
  return {
    run() {
      if (!active()) return Promise.resolve(null);
      pending ??= Promise.resolve().then(() => active() ? load(controller.signal) : null).then((value) => {
        if (!active()) return null;
        apply?.(value);
        return value;
      }).catch((error) => {
        if (active()) fail?.(error);
        return null;
      }).finally(() => { pending = undefined; });
      return pending;
    },
    close() { closed = true; controller.abort(); },
    active,
  };
}
