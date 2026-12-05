library(testthat)
library(data.table)

test_that("caliendo_parro_2015 runs to a classed kite_result", {
  ic <- make_fixture(seed = 11L)
  res <- update_equilibrium(
    model = caliendo_parro_2015,
    initial_conditions = ic,
    model_scenario = list(),
    settings = list(verbose = 0L, tolerance = 1e-4, vfactor = 0.1, max_iterations = 200)
  )
  expect_s3_class(res, "kite_result")
  expect_s3_class(res, "caliendo_parro_2015")
  expect_true(res$info$convergence)
  expect_true("wage_change" %in% names(res$output))
  expect_true("price_change" %in% names(res$output))
  expect_true("trade_share_new" %in% names(res$output))
})

test_that("caliendo_parro_2015 tariff scenario moves trade shares away from baseline", {
  ic <- make_fixture(seed = 22L)
  # destination = "c2" raises a 20% tariff on imports from all origins
  tariff_war <- data.table::copy(ic$tariff)
  tariff_war[destination == "c2", value := 1.2]

  res_baseline <- update_equilibrium(
    model = caliendo_parro_2015,
    initial_conditions = ic,
    model_scenario = list(),
    settings = list(verbose = 0L, tolerance = 1e-4, vfactor = 0.1, max_iterations = 200)
  )
  res_shock <- update_equilibrium(
    model = caliendo_parro_2015,
    initial_conditions = ic,
    model_scenario = list(tariff_new = tariff_war),
    settings = list(verbose = 0L, tolerance = 1e-4, vfactor = 0.1, max_iterations = 200)
  )

  base_dt <- res_baseline$output$trade_share_new
  shock_dt <- res_shock$output$trade_share_new
  merged <- merge(base_dt, shock_dt,
                  by = c("origin", "destination", "sector"),
                  suffixes = c("_base", "_shock"))
  expect_gt(max(abs(merged$value_shock - merged$value_base)), 1e-4)
})

test_that("process_results dispatches the caliendo_parro_2015 method", {
  ic <- make_fixture(seed = 33L)
  res <- update_equilibrium(
    model = caliendo_parro_2015,
    initial_conditions = ic,
    model_scenario = list(),
    settings = list(verbose = 0L, tolerance = 1e-4, vfactor = 0.1, max_iterations = 200)
  )
  processed <- process_results(res)
  expect_type(processed, "list")
})

test_that("caliendo_parro_2015 removes trade imbalances under trade_balance_rule = 'zero'", {
  ic <- make_consistent_fixture(seed = 11L)
  expect_gt(max(abs(ic$trade_balance$value)), 0)
  solve_without_policy_change <- function(rule) {
    update_equilibrium(
      model = caliendo_parro_2015,
      initial_conditions = ic,
      model_scenario = list(),
      settings = list(verbose = 0L, tolerance = 1e-10, vfactor = 0.3, max_iterations = 20000,
                      trade_balance_rule = rule)
    )
  }

  # the fixed rule reproduces the baseline in a single iteration
  res_fixed <- solve_without_policy_change("fixed")
  expect_equal(res_fixed$info$iterations, 1)
  expect_lt(max(abs(res_fixed$output$wage_change$value - 1)), 1e-8)
  expect_equal(implied_trade_balance(res_fixed), ic$trade_balance$value, tolerance = 1e-6)

  # removing the imbalances is a shock in itself: wages move and trade is balanced
  res_zero <- solve_without_policy_change("zero")
  expect_true(res_zero$info$convergence)
  expect_gt(res_zero$info$iterations, 1)
  expect_gt(max(abs(res_zero$output$wage_change$value - 1)), 1e-6)
  expect_lt(max(abs(implied_trade_balance(res_zero))), 1e-6)
})
