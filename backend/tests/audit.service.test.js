jest.mock("../src/repositories/admin.repository", () => ({
  listAuditLogs: jest.fn(),
}));

const adminRepository = require("../src/repositories/admin.repository");
const auditService = require("../src/services/audit.service");

describe("audit service", () => {
  beforeEach(() => {
    jest.clearAllMocks();
  });

  test("restricts Oracle audit records to administrators", async () => {
    await expect(
      auditService.listAuditLogs({ userId: 7, role: "ANALYST" }, 10),
    ).rejects.toMatchObject({ statusCode: 403 });
    expect(adminRepository.listAuditLogs).not.toHaveBeenCalled();
  });

  test("caps audit log reads and rejects invalid limits", async () => {
    await expect(
      auditService.listAuditLogs({ userId: 1, role: "ADMIN" }, 501),
    ).rejects.toMatchObject({ statusCode: 400 });
    expect(adminRepository.listAuditLogs).not.toHaveBeenCalled();

    adminRepository.listAuditLogs.mockResolvedValue([]);
    await auditService.listAuditLogs({ userId: 1, role: "ADMIN" });
    expect(adminRepository.listAuditLogs).toHaveBeenCalledWith(1, 200);
  });
});
