module Main (main) where

import FleetSpec (correrTestesFleet)
import RentalsSpec (correrTestesRentals)
import StatisticsSpec (correrTestesStatistics)
import System.Exit (exitFailure)

main :: IO ()
main = do
  okFleet <- correrTestesFleet
  okRentals <- correrTestesRentals
  okStatistics <- correrTestesStatistics
  if okFleet && okRentals && okStatistics then return () else exitFailure