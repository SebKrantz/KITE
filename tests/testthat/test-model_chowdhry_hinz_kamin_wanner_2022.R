library(testthat)
library(data.table)

test_that("chowdhry_hinz_kamin_wanner_2022 runs to a classed kite_result", {
  ic <- make_fixture(seed = 41L, coalition_members = c("c1", "c3"))
  res <- update_equilibrium(
    model = chowdhry_hinz_kamin_wanner_2022,
    initial_conditions = ic,
    model_scenario = list(),
    settings = list(verbose = 0L, tolerance = 1e-4, vfactor = 0.1, max_iterations = 200)
  )
  expect_s3_class(res, "kite_result")
  expect_s3_class(res, "chowdhry_hinz_kamin_wanner_2022")
  expect_true(res$info$convergence)
  expect_true("wage_change" %in% names(res$output))
  expect_true("trade_share_new" %in% names(res$output))
})

test_that("chowdhry_hinz_kamin_wanner_2022 coalition-applied tariff reduces target's foreign trade", {
  ic <- make_fixture(seed = 42L, coalition_members = c("c1", "c3"))
  tariff_sanction <- data.table::copy(ic$tariff)
  # coalition (c1, c3) tariffs the target (c2), bidirectional
  tariff_sanction[origin %in% c("c1", "c3") & destination == "c2", value := 1.5]
  tariff_sanction[origin == "c2" & destination %in% c("c1", "c3"), value := 1.5]

  res_baseline <- update_equilibrium(
    model = chowdhry_hinz_kamin_wanner_2022,
    initial_conditions = ic,
    model_scenario = list(),
    settings = list(verbose = 0L, tolerance = 1e-4, vfactor = 0.1, max_iterations = 200)
  )
  res_shock <- update_equilibrium(
    model = chowdhry_hinz_kamin_wanner_2022,
    initial_conditions = ic,
    model_scenario = list(tariff_new = tariff_sanction),
    settings = list(verbose = 0L, tolerance = 1e-4, vfactor = 0.1, max_iterations = 200)
  )

  base_dt <- res_baseline$output$trade_share_new
  shock_dt <- res_shock$output$trade_share_new

  # target (c2) trade with coalition members should fall in aggregate
  ts_base <- base_dt[(destination == "c2" & origin %in% c("c1", "c3")) |
                     (origin == "c2" & destination %in% c("c1", "c3")), sum(value)]
  ts_shock <- shock_dt[(destination == "c2" & origin %in% c("c1", "c3")) |
                      (origin == "c2" & destination %in% c("c1", "c3")), sum(value)]
  expect_lt(ts_shock, ts_base)
})

test_that("process_results dispatches the chowdhry_hinz_kamin_wanner_2022 method", {
  ic <- make_fixture(seed = 43L, coalition_members = c("c1"))
  res <- update_equilibrium(
    model = chowdhry_hinz_kamin_wanner_2022,
    initial_conditions = ic,
    model_scenario = list(),
    settings = list(verbose = 0L, tolerance = 1e-4, vfactor = 0.1, max_iterations = 200)
  )
  processed <- process_results(res)
  expect_type(processed, "list")
})

test_that("chowdhry_hinz_kamin_wanner_2022 agrees with caliendo_parro_2015 under trade_balance_rule = 'zero'", {
  # without a coalition the two models describe the same economy
  ic <- make_consistent_fixture(seed = 11L)
  settings <- list(verbose = 0L, tolerance = 1e-10, vfactor = 0.3, max_iterations = 20000,
                   trade_balance_rule = "zero")
  res_cp <- update_equilibrium(
    model = caliendo_parro_2015,
    initial_conditions = ic,
    model_scenario = list(),
    settings = settings
  )
  res_chkw <- update_equilibrium(
    model = chowdhry_hinz_kamin_wanner_2022,
    initial_conditions = ic,
    model_scenario = list(),
    settings = settings
  )
  expect_true(res_chkw$info$convergence)
  expect_lt(max(abs(implied_trade_balance(res_chkw))), 1e-6)

  merged <- merge(res_cp$output$trade_share_new, res_chkw$output$trade_share_new,
                  by = c("origin", "destination", "sector"),
                  suffixes = c("_cp", "_chkw"))
  expect_lt(max(abs(merged$value_cp - merged$value_chkw)), 1e-6)

  # the balance is reported by country, as under the other rules
  expect_s3_class(res_chkw$output$trade_balance_new, "data.table")
  expect_equal(res_chkw$output$trade_balance_new$value, rep(0, 3))
})
