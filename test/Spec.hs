module Main (main) where

import FleetSpec (correrTestesFleet)
import RentalsSpec (correrTestesRentals)
import System.Exit (exitFailure)

main :: IO ()
main = do
  okFleet <- correrTestesFleet
  okRentals <- correrTestesRentals
  if okFleet && okRentals then return () else exitFailure
