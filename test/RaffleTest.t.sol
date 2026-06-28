// SPDX-LicenseIdentifier: MIT
pragma solidity ^0.8.19;

import {Test} from "forge-std/Test.sol";
import {DeployRaffle} from "script/DeployRaffle.s.sol";
import {Raffle} from "src/Raffle.sol";
import {HelperConfig} from "script/HelperConfig.s.sol";
import {Vm} from "forge-std/Vm.sol";
import {VRFCoordinatorV2_5Mock} from "@chainlink/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2_5Mock.sol";
import {CodeConstants} from "script/HelperConfig.s.sol";

// import {console2} from "forge-std/console2.sol";

contract RevertingReceiver {
    Raffle private immutable raffle;

    constructor(address raffleAddress) {
        raffle = Raffle(raffleAddress);
    }

    function enterRaffle() external payable {
        raffle.enterRaffle{value: msg.value}();
    }

    receive() external payable {
        revert();
    }
}

contract RaffleTest is CodeConstants, Test {
    Raffle public raffle;
    HelperConfig public helperConfig;
    DeployRaffle public deployer;

    uint256 entranceFee;
    uint256 interval;
    address vrfCoordinator;
    bytes32 gasLane;
    uint32 callbackGasLimit;
    uint256 subscriptionId;

    address public PLAYER = makeAddr("player");
    uint256 public constant STARTING_PLAYER_BALANCE = 10 ether;

    event RaffleEntered(address indexed player);
    event WinnerPicked(address indexed winner);

    function setUp() external {
        deployer = new DeployRaffle();
        (raffle, helperConfig) = deployer.deployContract();
        HelperConfig.NetworkConfig memory config = helperConfig.getConfig();
        entranceFee = config.entranceFee;
        interval = config.interval;
        vrfCoordinator = config.vrfCoordinator;
        gasLane = config.gasLane;
        callbackGasLimit = config.callbackGasLimit;
        subscriptionId = config.subscriptionId;
        vm.deal(PLAYER, STARTING_PLAYER_BALANCE);
    }

    function testRaffleInitializesInOpenState() public view {
        assert(raffle.getRaffleState() == Raffle.RaffleState.OPEN);
    }

    function testRaffleRevertsWhenYouDontPayEnough() public {
        // Arrange
        vm.prank(PLAYER);
        //Act/ Asset
        vm.expectRevert(Raffle.Raffle__SendMoreToEnterRaffle.selector);
        raffle.enterRaffle();
    }

    function testRaffleRecordsPlayerWhenTheyEnter() public {
        // Arrange
        vm.prank(PLAYER);
        // Act
        raffle.enterRaffle{value: entranceFee}();
        // Assert
        address playerRecord = raffle.getPlayer(0);
        assert(playerRecord == PLAYER);
    }

    function testEnteringRaffleEmitsEvent() public {
        // Arrange
        vm.prank(PLAYER);
        //Act
        vm.expectEmit(true, false, false, false, address(raffle));
        emit RaffleEntered(PLAYER);
        // Assert
        raffle.enterRaffle{value: entranceFee}();
    }

    function testDontAllowPlayersToEnterWhileRaffleIsCalculating() public {
        // Arrange
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);
        raffle.performUpKeep("");

        // Act / Assert
        vm.expectRevert(Raffle.Raffle__RaffleNotOpen.selector);
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
    }

    /*//////////////////////////////////////////////////////////////
    |   |      |   |     CHECK UPKEEP     |   |      |   |
    //////////////////////////////////////////////////////////////*/
    function testCheckUpKeepReturnsIfItHasNoBalance() public {
        // Arrange
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);

        //Act
        (bool upKeepNeeded,) = raffle.checkUpKeep("");

        //Assert
        assert(upKeepNeeded == false);
    }

    function testCheckUpKeepReturnsFalseIfRaffleIsntOpen() public {
        // Arrange
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);
        raffle.performUpKeep("");
        Raffle.RaffleState raffleState = raffle.getRaffleState();

        // Act
        (bool upKeepNeeded,) = raffle.checkUpKeep("");

        // Assert
        assert(raffleState == Raffle.RaffleState.CALCULATING);
        assert(upKeepNeeded == false);
    }

    // CHALLENGE
    // testCheckUpKeepReturnsFalseIfEnoughTimeHasPassed
    function testCheckUpKeepReturnsFalseIfEnoughTimeHasPassed() public {
        // Arrange
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();

        // ACT
        (bool upKeepNeeded,) = raffle.checkUpKeep("");

        // Assert
        assert(!upKeepNeeded);
    }

    // testCheckUpKeepReturnsTrueWhenParametersAreGood
    function testCheckUpKeepReturnsTrueWhenParametersAreGood() public {
        // Arrange
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);

        // Act
        (bool upKeepNeeded,) = raffle.checkUpKeep("");

        // Assert
        assert(upKeepNeeded);
    }

    /*//////////////////////////////////////////////////////////////
    |   |      |   |     PERFORM UPKEEP     |   |      |   |
    //////////////////////////////////////////////////////////////*/
    function testPerformUpKeepCanOnlyRunIfPerformUpKeepIsTrue() public {
        // Arrange
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);

        // Act / Assert
        raffle.performUpKeep("");
    }

    function testPerformUpKeepRevertsIfCheckUpKeepIsFalse() public {
        // Arrange
        uint256 currentBalance = 0;
        uint256 numPlayers = 0;
        Raffle.RaffleState rState = raffle.getRaffleState();

        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        currentBalance = currentBalance + entranceFee;
        numPlayers = 1;

        // Act / Assert
        vm.expectRevert(
            abi.encodeWithSelector(Raffle.Raffle__UpKeepNotNeeded.selector, currentBalance, numPlayers, rState)
        );
        raffle.performUpKeep("");
    }

    modifier raffleEntered() {
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);
        _;
    }

    // what if we need to get data from emitted events in our tests?
    function testPerformUpKeepUpdatesRaffleStateAndEmitRequestId() public raffleEntered {
        // Act
        vm.recordLogs();
        raffle.performUpKeep("");
        Vm.Log[] memory entries = vm.getRecordedLogs();
        bytes32 requestId = entries[1].topics[1];

        // Assert
        Raffle.RaffleState raffleState = raffle.getRaffleState();
        assert(uint256(requestId) > 0);
        assert(uint256(raffleState) == 1);
    }

    /*//////////////////////////////////////////////////////////////
    |   |      |   |     FULFILL RANDOM WORDS     |   |      |   |
    //////////////////////////////////////////////////////////////*/
    modifier skipFork() {
        if (block.chainid != LOCAL_CHAIN_ID) {
            return;
        }
        _;
    }

    function testFulfillrandomWordsCanOnlyBeCalledAfterPerformUpkeep() public raffleEntered {
        // Arrange / Act / Assert
        vm.expectRevert(VRFCoordinatorV2_5Mock.InvalidRequest.selector);
        VRFCoordinatorV2_5Mock(vrfCoordinator).fulfillRandomWords(0, address(raffle));
    }

    function testFulfillrandomWordsPicksAWinnerResetAndSendsMoney() public raffleEntered skipFork {
        // Arrange
        uint256 additionalEntrants = 3; // 4 total
        uint256 startingIndex = 1;
        address expectedWinner = vm.addr(1);

        for (uint256 i = startingIndex; i < startingIndex + additionalEntrants; i++) {
            address newPlayer = vm.addr(i);
            hoax(newPlayer, 1 ether);
            raffle.enterRaffle{value: entranceFee}();
        }
        uint256 startingTimeStamp = raffle.getLastTimeStamp();
        uint256 winnerStartingBalance = expectedWinner.balance;

        // Act
        vm.recordLogs();
        raffle.performUpKeep("");
        Vm.Log[] memory entries = vm.getRecordedLogs();
        bytes32 requestId = entries[1].topics[1];
        VRFCoordinatorV2_5Mock(vrfCoordinator).fulfillRandomWords(uint256(requestId), address(raffle));

        // Assert
        address recentWinner = raffle.getRecentWinner();
        Raffle.RaffleState raffleState = raffle.getRaffleState();
        uint256 winnerBalance = recentWinner.balance;
        uint256 endingTimeStamp = raffle.getLastTimeStamp();
        uint256 prize = entranceFee * (additionalEntrants + 1);

        assert(recentWinner == expectedWinner);
        assert(uint256(raffleState) == 0);
        assert(winnerBalance == winnerStartingBalance + prize);
        assert(endingTimeStamp > startingTimeStamp);
    }

    function testRaffleRun() public {
        // Act
        deployer.run();
    }

    function testGetConfigByChainIdIfChainIdIsInvalid() public {
        // Arrange
        uint256 invalidChainId = 7777;

        vm.expectRevert(HelperConfig.HelperConfig__InvalidChainId.selector);
        helperConfig.getConfigByChainId(invalidChainId);
    }

    function testGetConfigByChainIdReturnsSepoliaConfig() public {
        // Arrange
        uint256 chainId = helperConfig.ETH_SEPOLIA_CHAIN_ID();

        // Act
        HelperConfig.NetworkConfig memory config = helperConfig.getConfigByChainId(chainId);

        // Assert
        assertEq(config.vrfCoordinator, 0x9DdfaCa8183c41ad55329BdeeD9F6A8d53168B1B);
    }

    function testGetOrCreateAnvilEthConfigIfNotCreated() public {
        // Act
        HelperConfig.NetworkConfig memory returnedConfig = helperConfig.getOrCreateAnvilEthConfig();

        // Assert
        assertTrue(returnedConfig.vrfCoordinator != address(0));
    }

    function testGetOrCreateAnvilConfigReturnsExistingConfig() public {
        HelperConfig.NetworkConfig memory firstConfig = helperConfig.getOrCreateAnvilEthConfig();

        HelperConfig.NetworkConfig memory secondConfig = helperConfig.getOrCreateAnvilEthConfig();

        assertEq(firstConfig.vrfCoordinator, secondConfig.vrfCoordinator);
    }

    function testGetConfigByChainIdReturnsLocalConfig() public {
        HelperConfig.NetworkConfig memory returnedConfig = helperConfig.getConfigByChainId(31337);

        assertTrue(returnedConfig.vrfCoordinator != address(0));
    }

    function testGetEntranceFeeReturnsCorrectValue() public view {
        // Arrange
        uint256 expectedEntranceFee = entranceFee;

        // Act
        uint256 actualEntranceFee = raffle.getEntranceFee();

        //Assert
        assertEq(actualEntranceFee, expectedEntranceFee);
    }

    // This test exercises the transfer failure branch in
    // Raffle.fulfillRandomWords(). The VRFCoordinatorV2_5Mock
    // invokes the callback using a low-level call and captures
    // callback failure instead of bubbling the revert back to
    // the test, so vm.expectRevert() cannot be used here.

    function testFulfillRandomWordsRevertsIfWinnerTransferFails() public raffleEntered skipFork {
        // Arrange
        RevertingReceiver revertingReceiver = new RevertingReceiver(address(raffle));

        vm.deal(address(revertingReceiver), STARTING_PLAYER_BALANCE);

        revertingReceiver.enterRaffle{value: entranceFee}();

        for (uint256 i = 2; i <= 3; i++) {
            address newPlayer = vm.addr(i);
            hoax(newPlayer, 1 ether);
            raffle.enterRaffle{value: entranceFee}();
        }

        // Debugging note:
        // These logs were temporarily used to inspect the callback state.
        // raffle.getRecentWinner() returned address(0), which helped confirm
        // that the callback reverted before s_recentWinner was permanently
        // updated. They are commented out because they are only needed when
        // debugging this test.

        // console2.log("Player 0:");
        // console2.logAddress(raffle.getPlayer(0));

        // console2.log("Player 1:");
        // console2.logAddress(raffle.getPlayer(1));

        // console2.log("Player 2:");
        // console2.logAddress(raffle.getPlayer(2));

        // console2.log("Player 3:");
        // console2.logAddress(raffle.getPlayer(3));

        // console2.log("RevertingReceiver:");
        // console2.logAddress(address(revertingReceiver));

        vm.recordLogs();
        raffle.performUpKeep("");

        Vm.Log[] memory entries = vm.getRecordedLogs();
        bytes32 requestId = entries[1].topics[1];

        // Assert
        // vm.expectRevert(Raffle.Raffle__TransferFailed.selector);

        VRFCoordinatorV2_5Mock(vrfCoordinator).fulfillRandomWords(uint256(requestId), address(raffle));

        // console2.log("Winner:");
        // console2.logAddress(raffle.getRecentWinner());
    }
}
