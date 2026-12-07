require "test_helper"

class LowStockAlertJobTest < ActiveJob::TestCase
  test "enqueues low-stock notifications only for active admins and ops managers" do
    active_admin = create_user(role: "admin")
    active_manager = create_user(role: "ops_manager")
    inactive_manager = User.create!(
      name: "Inactive Ops",
      email: "inactive-ops-#{SecureRandom.hex(4)}@fleetops.test",
      password: "test-password",
      role: "ops_manager",
      active: false
    )
    technician = create_user(role: "technician")

    supplier = Supplier.create!(name: "Alert Supplier #{SecureRandom.hex(3)}")
    at_threshold_part = Part.create!(
      sku: "LOW-#{SecureRandom.hex(4)}",
      name: "Alternator",
      supplier:,
      stock_quantity: 2,
      reorder_threshold: 2
    )
    healthy_part = Part.create!(
      sku: "OK-#{SecureRandom.hex(4)}",
      name: "Wiper Blade",
      supplier:,
      stock_quantity: 10,
      reorder_threshold: 2
    )

    LowStockAlertJob.perform_now

    enqueued_args = enqueued_jobs
      .select { |job| job["job_class"] == "NotificationProcessingJob" }
      .map { |job| job["arguments"].first.deep_symbolize_keys }

    [ active_admin.id, active_manager.id ].each do |recipient_id|
      key = "low-stock:#{Date.current}:#{recipient_id}:#{at_threshold_part.id}"
      match = enqueued_args.find { |args| args[:idempotency_key] == key }
      assert_not_nil match, "Expected low-stock alert for recipient #{recipient_id}"
      assert_equal "low_stock", match[:topic]
      assert_equal at_threshold_part.sku, match.dig(:payload, :sku)
      assert_equal 2, match.dig(:payload, :stock_quantity)
    end

    assert_empty enqueued_args.select { |args| [ inactive_manager.id, technician.id ].include?(args[:recipient_id]) }
    assert_empty enqueued_args.select { |args| args.dig(:payload, :part_id) == healthy_part.id }
  end

  test "executing enqueued low-stock alerts records processed notifications" do
    admin = create_user(role: "admin")
    supplier = Supplier.create!(name: "Alert Exec Supplier #{SecureRandom.hex(3)}")
    part = Part.create!(
      sku: "ZERO-#{SecureRandom.hex(4)}",
      name: "Coolant Sensor",
      supplier:,
      stock_quantity: 0,
      reorder_threshold: 3
    )
    key = "low-stock:#{Date.current}:#{admin.id}:#{part.id}"

    perform_enqueued_jobs do
      LowStockAlertJob.perform_now
    end

    notification = Notification.find_by(idempotency_key: key)
    assert_not_nil notification
    assert notification.processed_at?
    assert_equal part.id, notification.payload["part_id"]
  end
end
