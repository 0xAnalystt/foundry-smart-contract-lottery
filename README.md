# Smart Contract Lottery 
a decentralized raffle protocol, built with solidity and foundry that uses chainlink VRF for verifiable randomness and chainlink automation to actually select a winner

## Features
- Enter the raffle by paying entrance fee
- Automatically determine when its time to pay a winner
- Request verifiable randomness from chainlink VRF
- Randomnly select a winner
- Transfer the prize pool to the winner
- Reset the raffle for the next round
  
  ## Architecture / Workflow
  1. Users enter the raffle
  2. Player is stored
  3. Chainlink automation checks is upkeep is needed
  4. Chainlink VRF generates a random number
  5. fufillRandomWords() receives the random number 
  6. Winner is selected 
  7. Prize is transferred
  8. Raffle resets
   
   ## Projrct Structure
   - 'Src/' -contains the smart contracts
   - 'Test/' -contains the foundry test suite
   - 'Script/' -contains deployment and interaction scripts
   - 'Lib/' -contains external dependencies
  
  ## Tech Stack
  - Solidity
  - Foundry
  - Chainlink VRF
  - Chainlink automation
  - Forge
  - Anvil

## Installation
'''bash
git clone
cd
forge install
forge build
'''
## Running test
'''bash
forge test
forge coverage --report summary --no-match-coverage "script|mocks/"

## Security Considerations
- Custom errors for clear gas-efficient error handling
- Chainlink VRF for verifiable randomness
- State validation before winner selection
- Edge-case testing, including failed prize transfers 

## Coverage
- 100% line coverage on the core contracts
- 100% branch coverage on the core contracts 
- Deployment scripts and third-party mocks are excluded from coverage goals

## Future improvements
- Add a frontend interface
- Support multiple simultaneous raffles
- Allow configurable entrance fees
- Add NFT-based raffle ticket
- Add multiple prize pools
- Improve gas efficiency

## Author
- 0xAnalyst x Cyfrin
- GitHub: https://github.com/0xAnalystt
- LinkedIn:https://www.linkedin.com/in/hamatan-fidelis-19711b398/
- X: https//x.com/0xunderdogg

## License
- MIT

## Deployment
This project uses a foundry development script together with helperconfig to automate deployment
the deployment script automatically
- detects the active network
- loads the correct network configuration
- creates and funds a chainlink VRF subscription when deploying locally
- deploys the raffle contract
- registers the deployed contract as a VRF consumer

- Deploy locally
  start a local anvil node
  '''bash
  anvil
  '''

  in another terminal, deploy protocol:
  '''bash
  forge script script/DeployRaffle.s.sol --rpc-url-http://127.0.0.1:8545 --broadcast
  '''

  - Deploy to sepolia
configure the following enviroment variables in your .env file
- SEPOLIA_RPC_URL
- PRIVATE_KEY
- ETHERSCAN_API_KEY (optional for contract verification)
  
  - Deploy protocol
  '''bash
  forge script script/DeployRaffle.s.sol --rpc-url $SEPOLIA_RPC_URL --broadcast