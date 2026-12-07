BEGIN;
ALTER TABLE "MaintenanceSchedule" ADD COLUMN "cycle" INTEGER NOT NULL DEFAULT 1;
CREATE TABLE "MaintenanceTask" (
  id TEXT PRIMARY KEY,
  "scheduleId" TEXT NOT NULL REFERENCES "MaintenanceSchedule"(id) ON DELETE CASCADE ON UPDATE CASCADE,
  position INTEGER NOT NULL,
  title TEXT NOT NULL,
  description TEXT
);
CREATE INDEX "MaintenanceTask_scheduleId_position_idx" ON "MaintenanceTask"("scheduleId", position);

-- Existing schedules start with their original service as the first template item.
INSERT INTO "MaintenanceTask" (id, "scheduleId", position, title, description)
SELECT id, id, 0, title, description FROM "MaintenanceSchedule";

ALTER TABLE "AssetIssue"
  ADD COLUMN "maintenanceTaskId" TEXT REFERENCES "MaintenanceTask"(id) ON DELETE SET NULL ON UPDATE CASCADE,
  ADD COLUMN "maintenanceCycle" INTEGER;
CREATE UNIQUE INDEX "AssetIssue_maintenanceTaskId_maintenanceCycle_key" ON "AssetIssue"("maintenanceTaskId", "maintenanceCycle");
COMMIT;
