module Main (main) where

import Control.Monad (unless)
import FleetSpec (testesFleet)
import MessagesSpec (testesMessages)
import ParsingSpec (testesParsing)
import PricingSpec (testesPricing)
import RentalsSpec (testesRentals)
import ReportsSpec (testesReports)
import StatisticsSpec (testesStatistics)
import System.Exit (exitFailure)
import TestUtils (correrTestes)

-- Se algum teste falhar, o programa acaba com erro, e é assim que o cabal test sabe.
main :: IO ()
main = do
  resultados <- mapM (uncurry correrTestes)
    [ ("Pricing",    testesPricing)
    , ("Fleet",      testesFleet)
    , ("Rentals",    testesRentals)
    , ("Statistics", testesStatistics)
    , ("Parsing",    testesParsing)
    , ("Messages",   testesMessages)
    , ("Reports",    testesReports)
    ]
  unless (and resultados) exitFailure
