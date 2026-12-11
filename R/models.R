# The two networks, as plain arithmetic. Each takes x, an array of windows by seconds (40) by
# signals (VO2, VCO2, VE, PetO2, PetCO2), and returns one row per window: the outputs for the
# moderate, heavy and severe domains. Their weights are in R/sysdata.rda (data-raw/build.py).

window <- 40L

relu <- function(x) {
  x[x < 0] <- 0
  x
}

# Kernels are outputs by inputs
dense <- function(x, kernel, bias) sweep(x %*% t(kernel), 2, bias, "+")

# A causal convolution: each second sees itself and the ones before it, with zeros before the
# first. The kernel is outputs by seconds by inputs.
convolve_causal <- function(x, kernel, bias) {
  d <- dim(x)
  width <- dim(kernel)[2]
  padded <- array(0, c(d[1], d[2] + width - 1, d[3]))
  padded[, width - 1 + seq_len(d[2]), ] <- x
  y <- matrix(bias, d[1] * d[2], length(bias), byrow = TRUE)
  for (i in seq_len(width)) {
    slice <- padded[, i - 1 + seq_len(d[2]), , drop = FALSE]
    dim(slice) <- c(d[1] * d[2], d[3])
    y <- y + slice %*% t(kernel[, i, ])
  }
  array(y, c(d[1], d[2], length(bias)))
}

# The larger of each pair of seconds
pool <- function(x) {
  first <- seq(1, dim(x)[2], by = 2)
  pmax(x[, first, , drop = FALSE], x[, first + 1, , drop = FALSE])
}

rescale <- function(x, scale, shift) sweep(sweep(x, 3, scale, "*"), 3, shift, "+")

# Two convolutions, each pooled and rescaled, then four dense layers
run_cnn <- function(x, w) {
  x <- rescale(pool(convolve_causal(x, w$conv1_kernel, w$conv1_bias)), w$conv1_scale, w$conv1_shift)
  x <- rescale(pool(convolve_causal(x, w$conv2_kernel, w$conv2_bias)), w$conv2_scale, w$conv2_shift)
  n <- dim(x)[1]
  x <- matrix(aperm(x, c(1, 3, 2)), n)          # one row per window, each second's 64 values together
  x <- relu(dense(x, w$dense1_kernel, w$dense1_bias))
  x <- relu(dense(x, w$dense2_kernel, w$dense2_bias))
  x <- relu(dense(x, w$dense3_kernel, w$dense3_bias))
  stats::plogis(dense(x, w$output_kernel, w$output_bias))
}

# An LSTM layer feeding a GRU layer, 32 units each; the GRU's state averaged over the window
run_lstm <- function(x, w) {
  n <- dim(x)[1]
  units <- 32L
  gate <- function(m, i) m[, (i - 1) * units + seq_len(units), drop = FALSE]
  memory <- lstm <- gru <- total <- matrix(0, n, units)
  for (second in seq_len(dim(x)[2])) {
    # LSTM gates, in the order the weights hold them: input, forget, candidate, output
    g <- dense(matrix(x[, second, ], n), w$lstm_kernel, w$lstm_bias) + lstm %*% t(w$lstm_state_kernel)
    memory <- stats::plogis(gate(g, 2)) * memory + stats::plogis(gate(g, 1)) * tanh(gate(g, 3))
    lstm <- stats::plogis(gate(g, 4)) * tanh(memory)
    # GRU gates: update, reset, candidate. The reset gate applies to the state's own projection.
    a <- dense(lstm, w$gru_kernel, w$gru_bias)
    b <- dense(gru, w$gru_state_kernel, w$gru_state_bias)
    update <- stats::plogis(gate(a, 1) + gate(b, 1))
    reset <- stats::plogis(gate(a, 2) + gate(b, 2))
    gru <- update * gru + (1 - update) * tanh(gate(a, 3) + reset * gate(b, 3))
    total <- total + gru
  }
  y <- exp(dense(total / dim(x)[2], w$output_kernel, w$output_bias))
  y / rowSums(y)
}
