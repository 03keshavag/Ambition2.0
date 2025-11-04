// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

contract OptionsTrading is Ownable, ReentrancyGuard {
    struct Option {
        uint256 id;
        address underlyingAsset;
        uint256 strikePrice;
        uint256 expiryTime;
        bool isCall;
        address writer;
        address buyer;
        uint256 premium;
        uint256 quantity;
        OptionStatus status;
    }

    enum OptionStatus {
        Listed,
        Sold,
        Exercised,
        Expired
    }

    mapping(uint256 => Option) public options;
    mapping(address => uint256[]) public userOptions;
    mapping(address => uint256[]) public userPositions;
    
    uint256 public optionCount;
    uint256 public constant PLATFORM_FEE_PERCENTAGE = 2; // 2%

    event OptionListed(uint256 indexed optionId, address indexed writer, uint256 strikePrice, uint256 premium);
    event OptionSold(uint256 indexed optionId, address indexed buyer, uint256 premium);
    event OptionExercised(uint256 indexed optionId, address indexed exerciser, uint256 profit);
    event OptionExpired(uint256 indexed optionId);

    constructor() Ownable(msg.sender) {}

    function listOption(
        address underlyingAsset,
        uint256 strikePrice,
        uint256 expiryTime,
        bool isCall,
        uint256 premium,
        uint256 quantity
    ) external returns (uint256) {
        require(underlyingAsset != address(0), "Invalid underlying asset");
        require(strikePrice > 0, "Strike price must be greater than 0");
        require(expiryTime > block.timestamp, "Invalid expiry time");
        require(premium > 0, "Premium must be greater than 0");
        require(quantity > 0, "Quantity must be greater than 0");

        optionCount++;
        options[optionCount] = Option({
            id: optionCount,
            underlyingAsset: underlyingAsset,
            strikePrice: strikePrice,
            expiryTime: expiryTime,
            isCall: isCall,
            writer: msg.sender,
            buyer: address(0),
            premium: premium,
            quantity: quantity,
            status: OptionStatus.Listed
        });

        userOptions[msg.sender].push(optionCount);

        emit OptionListed(optionCount, msg.sender, strikePrice, premium);
        return optionCount;
    }

    function buyOption(uint256 optionId) external payable nonReentrant {
        Option storage option = options[optionId];
        require(option.status == OptionStatus.Listed, "Option not available");
        require(msg.value >= option.premium, "Insufficient premium payment");
        require(msg.sender != option.writer, "Cannot buy your own option");

        option.buyer = msg.sender;
        option.status = OptionStatus.Sold;

        userPositions[msg.sender].push(optionId);

        // Pay writer (minus platform fee)
        uint256 platformFee = (option.premium * PLATFORM_FEE_PERCENTAGE) / 100;
        uint256 writerPayment = option.premium - platformFee;
        payable(option.writer).transfer(writerPayment);

        emit OptionSold(optionId, msg.sender, option.premium);
    }

    function exerciseOption(uint256 optionId) external nonReentrant {
        Option storage option = options[optionId];
        require(option.buyer == msg.sender, "Not the option buyer");
        require(option.status == OptionStatus.Sold, "Option not sold");
        require(block.timestamp <= option.expiryTime, "Option expired");

        uint256 currentPrice = getCurrentPrice(option.underlyingAsset);
        uint256 profit = 0;

        if (option.isCall) {
            // Call option: profit if current price > strike price
            if (currentPrice > option.strikePrice) {
                profit = (currentPrice - option.strikePrice) * option.quantity;
            }
        } else {
            // Put option: profit if current price < strike price
            if (currentPrice < option.strikePrice) {
                profit = (option.strikePrice - currentPrice) * option.quantity;
            }
        }

        option.status = OptionStatus.Exercised;

        if (profit > 0) {
            payable(msg.sender).transfer(profit);
        }

        emit OptionExercised(optionId, msg.sender, profit);
    }

    function expireOption(uint256 optionId) external {
        Option storage option = options[optionId];
        require(block.timestamp > option.expiryTime, "Option not expired");
        require(option.status == OptionStatus.Sold, "Option not sold");

        option.status = OptionStatus.Expired;
        emit OptionExpired(optionId);
    }

    function getCurrentPrice(address asset) internal view returns (uint256) {
        // Simplified price oracle - in reality would use Chainlink or similar
        // For demo purposes, returning a fixed price
        return 1000; // $1000 per unit
    }

    function getOption(uint256 optionId) external view returns (
        uint256 id,
        address underlyingAsset,
        uint256 strikePrice,
        uint256 expiryTime,
        bool isCall,
        address writer,
        address buyer,
        uint256 premium,
        uint256 quantity,
        OptionStatus status
    ) {
        Option storage option = options[optionId];
        return (
            option.id,
            option.underlyingAsset,
            option.strikePrice,
            option.expiryTime,
            option.isCall,
            option.writer,
            option.buyer,
            option.premium,
            option.quantity,
            option.status
        );
    }

    function getUserOptions(address user) external view returns (uint256[] memory) {
        return userOptions[user];
    }

    function getUserPositions(address user) external view returns (uint256[] memory) {
        return userPositions[user];
    }

    function getTotalOptions() external view returns (uint256) {
        return optionCount;
    }

    function withdrawPlatformFees() external onlyOwner {
        payable(owner()).transfer(address(this).balance);
    }
}
