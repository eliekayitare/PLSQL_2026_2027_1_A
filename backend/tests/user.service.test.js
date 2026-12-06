jest.mock("../src/repositories/admin.repository", () => ({
  listUsers: jest.fn(),
  listRoles: jest.fn(),
  isUserIdentityTaken: jest.fn(),
  getUserById: jest.fn(),
  createUser: jest.fn(),
  updateUser: jest.fn(),
}));

const bcrypt = require("bcryptjs");
const adminRepository = require("../src/repositories/admin.repository");
const userService = require("../src/services/user.service");

describe("user management service", () => {
  beforeEach(() => {
    jest.clearAllMocks();
    adminRepository.isUserIdentityTaken.mockResolvedValue(false);
  });

  test("requires an administrator before reading user records", async () => {
    await expect(
      userService.listUsers({ userId: 7, role: "STOCK_MANAGER" }),
    ).rejects.toMatchObject({ statusCode: 403 });
    expect(adminRepository.listUsers).not.toHaveBeenCalled();
  });

  test("hashes new passwords and audits creation through the repository", async () => {
    adminRepository.listRoles.mockResolvedValue([
      { ROLE_ID: 1, ROLE_NAME: "ADMIN" },
      { ROLE_ID: 2, ROLE_NAME: "STOCK_CLERK" },
    ]);
    adminRepository.createUser.mockResolvedValue(31);
    adminRepository.getUserById.mockResolvedValue({
      USER_ID: 31,
      USERNAME: "clerk.one",
      ROLE_NAME: "STOCK_CLERK",
    });

    await expect(
      userService.createUser(
        { userId: 1, role: "ADMIN" },
        {
          username: "clerk.one",
          fullName: "Clerk One",
          email: "clerk@example.com",
          password: "A-long-temporary-password",
          roleName: "STOCK_CLERK",
        },
      ),
    ).resolves.toMatchObject({ USER_ID: 31 });

    const savedUser = adminRepository.createUser.mock.calls[0][1];
    expect(savedUser.passwordHash).not.toBe("A-long-temporary-password");
    await expect(
      bcrypt.compare("A-long-temporary-password", savedUser.passwordHash),
    ).resolves.toBe(true);
    expect(adminRepository.createUser).toHaveBeenCalledWith(
      1,
      expect.objectContaining({ roleId: 2, roleName: "STOCK_CLERK" }),
    );
  });

  test("prevents a user from changing their own role or deactivating themselves", async () => {
    await expect(
      userService.updateUser(
        { userId: 1, role: "ADMIN" },
        1,
        { roleName: "STOCK_CLERK" },
      ),
    ).rejects.toMatchObject({ statusCode: 403 });
    expect(adminRepository.updateUser).not.toHaveBeenCalled();

    await expect(
      userService.updateUser(
        { userId: 1, role: "ADMIN" },
        1,
        { isActive: false },
      ),
    ).rejects.toMatchObject({ statusCode: 403 });
    expect(adminRepository.updateUser).not.toHaveBeenCalled();
  });
});
