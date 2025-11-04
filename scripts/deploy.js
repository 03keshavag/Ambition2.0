const hre = require("hardhat");

async function main() {
  const [deployer] = await hre.ethers.getSigners();

  console.log("Deploying Options Trading contract with account:", deployer.address);

  const OptionsTrading = await hre.ethers.getContractFactory("OptionsTrading");
  const optionsTrading = await OptionsTrading.deploy();

  await optionsTrading.deployed();

  console.log("Options Trading deployed to:", optionsTrading.address);
}

main()
  .then(() => process.exit(0))
  .catch(error => {
    console.error(error);
    process.exit(1);
  });
