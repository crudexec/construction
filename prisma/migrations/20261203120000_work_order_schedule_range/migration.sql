BEGIN;

ALTER TABLE "WorkOrder" ADD COLUMN "scheduledEndDate" DATE,
  ADD CONSTRAINT "WorkOrder_schedule_range_check" CHECK (
    "scheduledEndDate" IS NULL OR
    ("scheduledDate" IS NOT NULL AND "scheduledEndDate" >= "scheduledDate"::date)
  );

-- Older orders created in the app only identified their asset through their issues.
UPDATE "WorkOrder" AS wo
SET "assetId" = linked."assetId"
FROM (
  SELECT wi."workOrderId", MIN(i."assetId") AS "assetId"
  FROM "WorkOrderIssue" AS wi
  JOIN "AssetIssue" AS i ON i.id = wi."issueId"
  GROUP BY wi."workOrderId"
  HAVING COUNT(DISTINCT i."assetId") = 1
) AS linked
JOIN "Asset" AS a ON a.id = linked."assetId"
WHERE wo.id = linked."workOrderId" AND wo."assetId" IS NULL
  AND wo."companyId" = a."companyId";

COMMIT;
