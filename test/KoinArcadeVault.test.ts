import type { HardhatEthersSigner } from "@nomicfoundation/hardhat-ethers/signers";
import { expect } from "chai";
import { ethers, upgrades } from "hardhat";
import type { FeeOnTransferMockToken, KoinArcadeVault, MockToken } from "../typechain-types";

describe("KoinArcadeVault", () => {
  let arcadeVault: KoinArcadeVault;
  let mockToken: MockToken;
  let feeOnTransferToken: FeeOnTransferMockToken;
  let owner: HardhatEthersSigner;
  let user: HardhatEthersSigner;
  let otherUser: HardhatEthersSigner;

  const INITIAL_SUPPLY = ethers.parseUnits("1000", 18);
  const DEPOSIT_AMOUNT = ethers.parseUnits("50", 18);

  beforeEach(async () => {
    const signers = await ethers.getSigners();
    if (signers.length < 3) throw new Error("Not enough signers");
    [owner, user, otherUser] = signers as [
      HardhatEthersSigner,
      HardhatEthersSigner,
      HardhatEthersSigner,
    ];

    const MockTokenFactory = await ethers.getContractFactory("MockToken");
    mockToken = await MockTokenFactory.deploy("Test Token", "TEST");
    await mockToken.waitForDeployment();

    const FeeOnTransferMockTokenFactory = await ethers.getContractFactory("FeeOnTransferMockToken");
    feeOnTransferToken = await FeeOnTransferMockTokenFactory.deploy(
      "Fee Token",
      "FEE",
      500,
      owner.address,
    );
    await feeOnTransferToken.waitForDeployment();

    const ArcadeVaultFactory = await ethers.getContractFactory("KoinArcadeVault");
    arcadeVault = (await upgrades.deployProxy(ArcadeVaultFactory, [owner.address], {
      kind: "uups",
    })) as unknown as KoinArcadeVault;
    await arcadeVault.waitForDeployment();

    await arcadeVault.addSupportedToken(await mockToken.getAddress());

    await mockToken.mint(user.address, INITIAL_SUPPLY);
    await mockToken.connect(user).approve(await arcadeVault.getAddress(), INITIAL_SUPPLY);

    await feeOnTransferToken.mint(user.address, INITIAL_SUPPLY);
    await feeOnTransferToken.connect(user).approve(await arcadeVault.getAddress(), INITIAL_SUPPLY);
  });

  it("sets owner and token metadata", async () => {
    expect(await arcadeVault.owner()).to.equal(owner.address);
    expect(await arcadeVault.isSupportedToken(await mockToken.getAddress())).to.be.true;
    expect(await arcadeVault.tokenDecimals(await mockToken.getAddress())).to.equal(18);
  });

  it("accepts deposits for supported tokens", async () => {
    await expect(arcadeVault.connect(user).deposit(await mockToken.getAddress(), DEPOSIT_AMOUNT))
      .to.emit(arcadeVault, "Deposited")
      .withArgs(user.address, await mockToken.getAddress(), DEPOSIT_AMOUNT);

    expect(await mockToken.balanceOf(await arcadeVault.getAddress())).to.equal(DEPOSIT_AMOUNT);
  });

  it("allows owner withdrawals", async () => {
    await arcadeVault.connect(user).deposit(await mockToken.getAddress(), DEPOSIT_AMOUNT);

    await expect(
      arcadeVault.adminWithdraw(await mockToken.getAddress(), user.address, DEPOSIT_AMOUNT),
    )
      .to.emit(arcadeVault, "Withdrawn")
      .withArgs(user.address, await mockToken.getAddress(), DEPOSIT_AMOUNT);

    expect(await mockToken.balanceOf(user.address)).to.equal(INITIAL_SUPPLY);
  });

  it("allows owner withdrawals after a token is delisted", async () => {
    await arcadeVault.connect(user).deposit(await mockToken.getAddress(), DEPOSIT_AMOUNT);
    await arcadeVault.removeSupportedToken(await mockToken.getAddress());

    await expect(
      arcadeVault.adminWithdraw(await mockToken.getAddress(), otherUser.address, DEPOSIT_AMOUNT),
    )
      .to.emit(arcadeVault, "Withdrawn")
      .withArgs(otherUser.address, await mockToken.getAddress(), DEPOSIT_AMOUNT);

    expect(await mockToken.balanceOf(otherUser.address)).to.equal(DEPOSIT_AMOUNT);
  });

  it("allows batch withdrawals", async () => {
    await arcadeVault.connect(user).deposit(await mockToken.getAddress(), DEPOSIT_AMOUNT);

    const recipients = [owner.address, user.address];
    const amounts = [ethers.parseUnits("10", 18), ethers.parseUnits("5", 18)];

    await expect(arcadeVault.adminWithdrawBatch(await mockToken.getAddress(), recipients, amounts))
      .to.emit(arcadeVault, "WithdrawnBatch")
      .withArgs(await mockToken.getAddress(), amounts[0] + amounts[1], recipients.length);

    expect(await mockToken.balanceOf(owner.address)).to.equal(amounts[0]);
    expect(await mockToken.balanceOf(user.address)).to.equal(
      INITIAL_SUPPLY - DEPOSIT_AMOUNT + amounts[1],
    );
  });

  it("emits the actual received amount for fee-on-transfer token deposits", async () => {
    await arcadeVault.addSupportedToken(await feeOnTransferToken.getAddress());

    const requestedAmount = ethers.parseUnits("20", 18);
    const expectedReceivedAmount = ethers.parseUnits("19", 18);

    await expect(arcadeVault.connect(user).deposit(await feeOnTransferToken.getAddress(), requestedAmount))
      .to.emit(arcadeVault, "Deposited")
      .withArgs(user.address, await feeOnTransferToken.getAddress(), expectedReceivedAmount);

    expect(await feeOnTransferToken.balanceOf(await arcadeVault.getAddress())).to.equal(
      expectedReceivedAmount,
    );
  });

  it("keeps supported tokens removable after swap-and-pop updates", async () => {
    const otherTokenFactory = await ethers.getContractFactory("MockToken");
    const tokenB = await otherTokenFactory.deploy("Other", "OTH");
    await tokenB.waitForDeployment();

    await arcadeVault.addSupportedToken(await feeOnTransferToken.getAddress());
    await arcadeVault.addSupportedToken(await tokenB.getAddress());

    await arcadeVault.removeSupportedToken(await mockToken.getAddress());
    await arcadeVault.removeSupportedToken(await tokenB.getAddress());

    expect(await arcadeVault.isSupportedToken(await feeOnTransferToken.getAddress())).to.be.true;
    expect(await arcadeVault.isSupportedToken(await tokenB.getAddress())).to.be.false;
  });

  it("prevents unsupported tokens", async () => {
    const otherTokenFactory = await ethers.getContractFactory("MockToken");
    const otherToken = await otherTokenFactory.deploy("Other", "OTH");
    await otherToken.waitForDeployment();

    await expect(
      arcadeVault.connect(user).deposit(await otherToken.getAddress(), DEPOSIT_AMOUNT),
    )
      .to.be.revertedWithCustomError(arcadeVault, "UnsupportedToken")
      .withArgs(await otherToken.getAddress());
  });
});
