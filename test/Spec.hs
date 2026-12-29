module Main (main) where

import FleetSpec (correrTestesFleet)
import ParsingSpec (correrTestesParsing)
import RentalsSpec (correrTestesRentals)
import StatisticsSpec (correrTestesStatistics)
import System.Exit (exitFailure)

main :: IO ()
main = do
  okFleet <- correrTestesFleet
  okParsing <- correrTestesParsing
  okRentals <- correrTestesRentals
  okStatistics <- correrTestesStatistics
  if okFleet && okParsing && okRentals && okStatistics then return () else exitFailure
