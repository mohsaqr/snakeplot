# Extract the tables of a serpentine plot's layout

[`as.data.frame()`](https://rdrr.io/r/base/as.data.frame.html) returns a
table of a `snake_layout` object, chosen by `what`: the geometry of the
bands, the correlations printed at the U-turns, or the size of the
canvas. The plot functions return their layout invisibly as a
`snake_layout` object.

## Usage

``` r
# S3 method for class 'snake_layout'
as.data.frame(
  x,
  row.names = NULL,
  optional = FALSE,
  what = c("bands", "correlations", "canvas"),
  ...
)
```

## Arguments

- x:

  A `snake_layout`, as returned by
  [`survey_snake()`](https://pak.dynasite.org/Snakeplot/reference/survey_snake.md),
  [`survey_sequence()`](https://pak.dynasite.org/Snakeplot/reference/survey_sequence.md),
  [`sequential_dist()`](https://pak.dynasite.org/Snakeplot/reference/sequential_dist.md),
  [`activity_snake()`](https://pak.dynasite.org/Snakeplot/reference/activity_snake.md)
  or
  [`line_snake()`](https://pak.dynasite.org/Snakeplot/reference/line_snake.md).

- row.names, optional:

  Not used; present for compatibility with the generic.

- what:

  Which table: `"bands"` (default), `"correlations"` or `"canvas"`.

- ...:

  Not used.

## Value

A data frame.

- `"bands"`: one row per band, in drawing order, with columns `i` (band
  index from 0), `y_center`, `y_top`, `y_bottom`, `x_left`, `x_right`
  (plot units), `direction` (`"ltr"` or `"rtl"`, the direction of the
  U-turn geometry) and `read_direction` (the direction in which the
  band's content is read). For a spiral (`orientation = "spiral"`) one
  row per turn, with columns `i`, `r_start` and `r_end` (radius of the
  ribbon's centre line where the turn starts and ends, in plot units),
  `theta_start` and `theta_end` (angle travelled, in radians, from 0 at
  12 o'clock), and `direction` and `read_direction` (`"cw"` clockwise or
  `"ccw"` anticlockwise). For a wave (`orientation = "wave"`) one row
  per stroke, with columns `i`, `x_center`, `y_top`, `y_bottom` (the
  straight part of the stroke, in plot units), and `direction` and
  `read_direction` (`"ttb"` down or `"btt"` up). A zigzag or serpent has
  the same columns, with `x_center` the middle of the band and `y_top`,
  `y_bottom` the highest and lowest points of the ribbon's centre line.

- `"correlations"`: one row per U-turn with columns `from`, `to` (item
  names), `r` (Pearson correlation across the respondents who answered
  both items) and `n` (their number); available for
  `survey_snake(arc_fill = "correlation")`.

- `"canvas"`: one row with the `width` and `height` of the canvas in
  plot units.

## Conditions

`snakeplot_no_table` when `what = "correlations"` and the plot was not
drawn with `arc_fill = "correlation"`.

## See also

[`survey_snake()`](https://pak.dynasite.org/Snakeplot/reference/survey_snake.md)
for the correlation arcs.

## Examples

``` r
layout <- survey_snake(ema_emotions, sort_by = "mean",
                       arc_fill = "correlation")

as.data.frame(layout, what = "correlations")
#>        from        to          r   n
#> 1     Angry    Afraid  0.4956768 280
#> 2    Afraid       Sad  0.6265477 280
#> 3       Sad   Worried  0.6583303 280
#> 4   Worried Exhausted  0.5565039 280
#> 5 Exhausted    Lively -0.5216248 280
#> 6    Lively   Relaxed  0.5865753 280
#> 7   Relaxed  Cheerful  0.6546337 280
#> 8  Cheerful  Balanced  0.6560112 280
#> 9  Balanced     Happy  0.6614124 280
as.data.frame(layout)
#>    i y_center y_top y_bottom x_left x_right direction read_direction
#> 1  0       44    30       58    143     643       ltr            ltr
#> 2  1       90    76      104    143     643       rtl            rtl
#> 3  2      136   122      150    143     643       ltr            ltr
#> 4  3      182   168      196    143     643       rtl            rtl
#> 5  4      228   214      242    143     643       ltr            ltr
#> 6  5      274   260      288    143     643       rtl            rtl
#> 7  6      320   306      334    143     643       ltr            ltr
#> 8  7      366   352      380    143     643       rtl            rtl
#> 9  8      412   398      426    143     643       ltr            ltr
#> 10 9      458   444      472    143     643       rtl            rtl

# The turns of a spiral
beeps <- subset(ema_beeps, id == "xcVDLRQOwn", select = start_time)
spiral <- activity_snake(beeps, orientation = "spiral", show_total = FALSE)

as.data.frame(spiral)
#>     i   r_start    r_end theta_start theta_end direction read_direction
#> 1   0  79.57747 113.5775    0.000000  6.283185        cw             cw
#> 2   1 113.57747 147.5775    6.283185 12.566371        cw             cw
#> 3   2 147.57747 181.5775   12.566371 18.849556        cw             cw
#> 4   3 181.57747 215.5775   18.849556 25.132741        cw             cw
#> 5   4 215.57747 249.5775   25.132741 31.415927        cw             cw
#> 6   5 249.57747 283.5775   31.415927 37.699112        cw             cw
#> 7   6 283.57747 317.5775   37.699112 43.982297        cw             cw
#> 8   7 317.57747 351.5775   43.982297 50.265482        cw             cw
#> 9   8 351.57747 385.5775   50.265482 56.548668        cw             cw
#> 10  9 385.57747 419.5775   56.548668 62.831853        cw             cw
#> 11 10 419.57747 453.5775   62.831853 69.115038        cw             cw
#> 12 11 453.57747 487.5775   69.115038 75.398224        cw             cw
#> 13 12 487.57747 521.5775   75.398224 81.681409        cw             cw
#> 14 13 521.57747 555.5775   81.681409 87.964594        cw             cw
```
