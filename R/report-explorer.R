coverage_html <- function(result) {
  if (is.null(result$coverage)) {
    return("")
  }
  paste0(
    "<h2>Search coverage</h2>",
    "<p>Distances retain their own units. The selected kill follows the declared family priority; ",
    "it is not a global minimum across unlike perturbations.</p>",
    "<p>Approximate searches report the smallest kill found. No kill found means only that the stated search did not find one. ",
    "Post-attack p-values describe the perturbed fit; the search does not provide a new confirmatory test.</p>",
    plain_table_html(result$coverage),
    "<p>Counts cover refits routed through falsifyr. Rejected candidates were blocked by constraints before fitting. ",
    "Completed means the requested procedure finished, not that every possible perturbation was searched.</p>"
  )
}

plain_table_html <- function(table) {
  if (!is.data.frame(table) || !nrow(table)) {
    return("<p>No stored results.</p>")
  }
  table <- table[, !vapply(table, is.list, logical(1)), drop = FALSE]
  header <- paste0("<th scope='col'>", esc(names(table)), "</th>", collapse = "")
  rows <- vapply(seq_len(nrow(table)), function(i) {
    cells <- vapply(table, function(column) {
      value <- column[i]
      if (is.numeric(value)) value <- if (is.finite(value)) format(signif(value, 5), trim = TRUE) else "NA"
      paste0("<td>", esc(as.character(value)), "</td>")
    }, "")
    paste0("<tr>", paste(cells, collapse = ""), "</tr>")
  }, "")
  paste0(
    "<table><thead><tr>", header, "</tr></thead><tbody>",
    paste(rows, collapse = ""), "</tbody></table>"
  )
}

cached_explorer_html <- function(result) {
  table <- result$attacks
  if (!nrow(table)) {
    return("")
  }
  options <- paste0("<option value='", seq_len(nrow(table)), "'>", esc(table$attack_name), "</option>", collapse = "")
  sections <- vapply(seq_len(nrow(table)), function(i) {
    payload <- table$payload[[i]]
    curve <- payload$curve %||% payload$specifications %||% payload$bounds
    ids <- payload$row_ids
    if (is.null(ids) && length(payload$rows) && !is.null(result$replay$data)) {
      ids <- rownames(result$replay$data)[payload$rows]
    }
    details <- paste0(
      "<p>", esc(table$explanation[i]), "</p>",
      "<p>Distance: ", esc(fmt_num(table$kill_distance[i])), " ",
      esc(if ("distance_unit" %in% names(table)) table$distance_unit[i] else ""), "</p>"
    )
    if (length(ids)) {
      details <- paste0(
        details, "<p>Changed or removed row IDs: <code>",
        esc(paste(ids, collapse = ", ")), "</code></p>"
      )
    }
    if (is.data.frame(curve)) details <- paste0(details, curve_svg(curve), plain_table_html(curve))
    paste0(
      "<section class='cached-attack' data-attack='", i, "'", if (i > 1L) " hidden" else "", ">",
      "<h3>", esc(table$attack_name[i]), "</h3>", details, "</section>"
    )
  }, "")
  paste0(
    "<h2>Explore stored evidence</h2>",
    "<p>These controls select cached results. They do not run new models.</p>",
    "<label for='attack-choice'>Attack</label> <select id='attack-choice'>", options, "</select>",
    paste(sections, collapse = ""),
    "<noscript><p>Enable JavaScript to switch attacks; all results remain in the tables below.</p></noscript>",
    "<script>document.getElementById('attack-choice').addEventListener('change',function(){",
    "document.querySelectorAll('.cached-attack').forEach(function(section){",
    "section.hidden=section.dataset.attack!==document.getElementById('attack-choice').value;});});</script>"
  )
}

curve_svg <- function(curve) {
  if (!"estimate" %in% names(curve)) {
    return("")
  }
  x_name <- intersect(c("rows_removed", "groups_removed", "level", "omitted_count"), names(curve))[1]
  if (is.na(x_name)) {
    return("")
  }
  valid <- is.finite(curve[[x_name]]) & is.finite(curve$estimate)
  curve <- curve[valid, , drop = FALSE]
  if (nrow(curve) < 2L) {
    return("")
  }
  xr <- range(curve[[x_name]])
  yr <- range(c(curve$estimate, curve$conf_low, curve$conf_high), finite = TRUE)
  if (diff(xr) == 0 || diff(yr) == 0) {
    return("")
  }
  x <- 55 + 600 * (curve[[x_name]] - xr[1]) / diff(xr)
  y <- 220 - 180 * (curve$estimate - yr[1]) / diff(yr)
  points <- paste(paste(round(x, 2), round(y, 2), sep = ","), collapse = " ")
  intervals <- ""
  if (all(c("conf_low", "conf_high") %in% names(curve))) {
    low <- 220 - 180 * (curve$conf_low - yr[1]) / diff(yr)
    high <- 220 - 180 * (curve$conf_high - yr[1]) / diff(yr)
    usable <- is.finite(low) & is.finite(high)
    intervals <- paste0("<line x1='", round(x[usable], 2), "' x2='", round(x[usable], 2),
      "' y1='", round(low[usable], 2), "' y2='", round(high[usable], 2), "' stroke='#68737d'/>",
      collapse = ""
    )
  }
  marks <- if (anyDuplicated(curve[[x_name]])) {
    paste0("<circle cx='", round(x, 2), "' cy='", round(y, 2), "' r='3' fill='#1f2933'/>", collapse = "")
  } else {
    paste0("<polyline points='", points, "' fill='none' stroke='#1f2933' stroke-width='2'/>")
  }
  paste0(
    "<svg viewBox='0 0 700 270' role='img' aria-label='Stored estimates and available intervals'>",
    "<path d='M55 35V220H660' fill='none' stroke='#68737d'/>", intervals,
    marks,
    "<text x='55' y='252'>", esc(x_name), " (", fmt_num(xr[1]), " to ", fmt_num(xr[2]), ")</text>",
    "<text x='55' y='22'>Estimate (", fmt_num(yr[1]), " to ", fmt_num(yr[2]), ")</text></svg>"
  )
}
