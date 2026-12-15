# zero_grad

A micrograd-style reverse-mode autograd engine written in Zig, with an
interactive [Raylib](https://www.raylib.com/) window that renders the
computation graph — a port of Andrej Karpathy's
[micrograd](https://github.com/karpathy/micrograd) and its `draw_dot`
visualization.

## Demo

<!-- 🎞️ GIF: convert the recording to a gif, e.g.
     ffmpeg -i assets/demo.mp4 -vf "fps=10,scale=800:-1:flags=lanczos" assets/demo.gif
     (a committed .gif renders inline with image syntax, unlike .mp4) -->
![draw_dot visualizer demo](assets/demo.gif)

## Features

- **Autograd core** (`src/value.zig`) — scalar `Value` nodes that record their
  children (`_prev`) and operation (`_op`), a DFS topological sort, and
  reverse-mode `backward()` that **accumulates** gradients (so reused nodes
  get correct grads).
- **Ops:** `add`, `sub`, `mul`, `div`, `exp`, `tanh`, `pow` — each accepts
  another `*Value` or any numeric scalar (scalars are wrapped in the graph
  automatically).
- **Arena memory model** — all values and parameters live in the `Graph`'s
  arenas; one `deinit` tears everything down, no per-node frees.
- **Neural nets** (`src/neuron.zig`) — `Neuron` / `Layer` / `MLP` mirroring
  micrograd's `nn.py`, with `parameters()` for optimizer loops.
- **Visualizer** (`src/draw_dot.zig`) — renders the graph like micrograd's
  `draw_dot`: value boxes with `label | data | grad`, op ovals between them.

## Build & Run

Requires **Zig 0.17.0**:

```sh
zig build          # compile
zig build run      # compile + open the draw_dot window
```

Dependencies (`raylib-zig`) are fetched into `zig-pkg/` on first build.

## Examples

`src/example/` contains ports of the micrograd lecture examples. Enable one
by uncommenting its call in `src/main.zig`:

| Example | What it shows |
|---|---|
| `ex1` | Manual backprop of `L = d*f` — grads computed by hand |
| `ex2` | One neuron `tanh(x1*w1 + x2*w2 + b)`, forward + automatic `backward()` |
| `ex3` | Same neuron, but tanh broken into `exp`/`sub`/`div` primitives |
| `ex4` | Full training loop: MLP `3→4→4→1`, MSE loss, 20 SGD steps — logs per-step loss and final predictions, then draws the loss graph |

## Visualizer controls

| Input | Action |
|---|---|
| Drag | Pan |
| Scroll | Zoom (0.1–4.0) |
| `R` | Reset camera / auto-fit |
| `Esc` | Close window |

## Roadmap — gaps vs. micrograd

Things micrograd has that zero_grad doesn't (yet):

- [ ] `zero_grad()` helper + an `SGD`/optimizer abstraction (the step loop is
      currently inline in `ex4`)
- [ ] Loss-function library (MSE / hinge / softmax cross-entropy as reusable
      code, not hand-rolled per example)
- [ ] More activations & ops: `relu`, `log`, `sigmoid`, `neg`
- [ ] The full `demo.ipynb` equivalent — a two-moons-style dataset trained to
      ~100% accuracy
- [ ] Gradient tests (micrograd's `test_engine.py` checks every op against
      PyTorch) — at minimum against hand-computed values
- [ ] A `zig test` step in `build.zig`

## License

Distributed under the [MIT License](LICENSE). © 2026 imsuchatcode

## Acknowledgments

- [Karpathy's micrograd](https://github.com/karpathy/micrograd) — the project
  this mirrors intentionally, Zig naming kept close to the Python original.
- [The spelled-out intro to neural networks and backpropagation: building micrograd](https://www.youtube.com/watch?v=VMj-3S1tku0)
