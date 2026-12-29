module Main (main) where

import FleetSpec (correrTestesFleet)
import MessagesSpec (correrTestesMessages)
import ParsingSpec (correrTestesParsing)
import RentalsSpec (correrTestesRentals)
import StatisticsSpec (correrTestesStatistics)
import System.Exit (exitFailure)

main :: IO ()
main = do
  okFleet <- correrTestesFleet
  okMessages <- correrTestesMessages
  okParsing <- correrTestesParsing
  okRentals <- correrTestesRentals
  okStatistics <- correrTestesStatistics
  if okFleet && okMessages && okParsing && okRentals && okStatistics then return () else exitFailure
