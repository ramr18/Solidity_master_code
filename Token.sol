pragma solidity 0.7.0;

import "./IERC20.sol";
import "./IMintableToken.sol";
import "./IDividends.sol";
import "./SafeMath.sol";

contract Token is IERC20, IMintableToken, IDividends {

  using SafeMath for uint256;
  uint256 public totalSupply;
  uint256 public decimals = 18;
  string public name = "Test token";
  string public symbol = "TEST";
  mapping (address => uint256) public balanceOf;
  
  mapping (address => mapping (address => uint256)) public allowances;

  // For tracking token holders
  address[] private holders;
  mapping (address => uint256) private holderIndex; // 1-based index (0 means not in list)

  // For tracking dividends
  mapping (address => uint256) public withdrawableDividends;

  //  function to update holder list
  function _updateHolders(address account) private {
    bool isCurrentHolder = holderIndex[account] != 0;
    bool shouldBeHolder = balanceOf[account] > 0;

    if (shouldBeHolder && !isCurrentHolder) {
      // Add account to holders
      holders.push(account);
      holderIndex[account] = holders.length; // 1-based index
    } else if (!shouldBeHolder && isCurrentHolder) {
      // Remove account from holders
      uint256 index = holderIndex[account];
      address lastHolder = holders[holders.length - 1];
      holders[index - 1] = lastHolder;
      holderIndex[lastHolder] = index;
      holders.pop();
      holderIndex[account] = 0;
    }
  }

  // IERC20

  function allowance(address owner, address spender) external view override returns (uint256) {
    return allowances[owner][spender];
  }

  function transfer(address to, uint256 value) external override returns (bool) {
    require(balanceOf[msg.sender] >= value, "Insufficient balance");
    require(to != address(0), "Invalid address");

    balanceOf[msg.sender] = balanceOf[msg.sender].sub(value);
    balanceOf[to] = balanceOf[to].add(value);

    _updateHolders(msg.sender);
    _updateHolders(to);

    return true;
  }

  function approve(address spender, uint256 value) external override returns (bool) {
    allowances[msg.sender][spender] = value;
    return true;
  }

  function transferFrom(address from, address to, uint256 value) external override returns (bool) {
    require(balanceOf[from] >= value, "Insufficient balance");
    require(allowances[from][msg.sender] >= value, "Allowance exceeded");
    require(to != address(0), "Invalid address");

    balanceOf[from] = balanceOf[from].sub(value);
    balanceOf[to] = balanceOf[to].add(value);
    allowances[from][msg.sender] = allowances[from][msg.sender].sub(value);

    _updateHolders(from);
    _updateHolders(to);

    return true;
  }

  // IMintableToken

  function mint() external payable override {
    require(msg.value > 0, "Must send ETH to mint");

    balanceOf[msg.sender] = balanceOf[msg.sender].add(msg.value);
    totalSupply = totalSupply.add(msg.value);

    _updateHolders(msg.sender);
  }

  function burn(address payable dest) external override {
    uint256 amount = balanceOf[msg.sender];
    require(amount > 0, "Nothing to burn");

    balanceOf[msg.sender] = 0;
    totalSupply = totalSupply.sub(amount);

    _updateHolders(msg.sender);

    dest.transfer(amount);
  }

  // IDividends

  function getNumTokenHolders() external view override returns (uint256) {
    return holders.length;
  }

  function getTokenHolder(uint256 index) external view override returns (address) {
    require(index > 0, "Index must be >= 1");
    require(index <= holders.length, "Index out of bounds");
    return holders[index - 1];
  }

  function recordDividend() external payable override {
    require(msg.value > 0, "Must send ETH to record dividend");

    // Distribute dividend proportionally to all current holders
    for (uint256 i = 0; i < holders.length; i++) {
      address holder = holders[i];
      uint256 holderBalance = balanceOf[holder];
      // Calculate proportional dividend: (holder balance / total supply) * dividend amount
      uint256 dividend = holderBalance.mul(msg.value).div(totalSupply);
      withdrawableDividends[holder] = withdrawableDividends[holder].add(dividend);
    }
  }

  function getWithdrawableDividend(address payee) external view override returns (uint256) {
    return withdrawableDividends[payee];
  }

  function withdrawDividend(address payable dest) external override {
    uint256 amount = withdrawableDividends[msg.sender];
    withdrawableDividends[msg.sender] = 0;
    dest.transfer(amount);
  }
}