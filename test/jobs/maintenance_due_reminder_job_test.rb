require "test_helper"

class MaintenanceDueReminderJobTest < ActiveJob::TestCase
  test "enqueues reminders only for active ops managers and ready vehicles overdue for inspection" do
    active_manager = create_user(role: "ops_manager")
    inactive_manager = User.create!(
      name: "Inactive Manager",
      email: "inactive-mgr-#{SecureRandom.hex(4)}@fleetops.test",
      password: "test-password",
      role: "ops_manager",
      active: false
    )
    technician = create_user(role: "technician")
    admin = create_user(role: "admin")

    overdue_vehicle = create_vehicle(status: "ready")
    overdue_vehicle.update!(last_inspected_at: 91.days.ago)

    never_inspected_vehicle = create_vehicle(status: "ready")
    never_inspected_vehicle.update!(last_inspected_at: nil)

    recent_vehicle = create_vehicle(status: "ready")
    recent_vehicle.update!(last_inspected_at: 10.days.ago)

    in_repair_overdue = create_vehicle(status: "in_repair")
    in_repair_overdue.update!(last_inspected_at: 120.days.ago)

    MaintenanceDueReminderJob.perform_now

    enqueued_args = enqueued_jobs
      .select { |job| job["job_class"] == "NotificationProcessingJob" }
      .map { |job| job["arguments"].first.deep_symbolize_keys }

    expected_keys = [
      "maintenance-due:#{Date.current}:#{active_manager.id}:#{overdue_vehicle.id}",
      "maintenance-due:#{Date.current}:#{active_manager.id}:#{never_inspected_vehicle.id}"
    ]

    expected_keys.each do |key|
      match = enqueued_args.find { |args| args[:idempotency_key] == key }
      assert_not_nil match, "Expected reminder job with idempotency_key #{key}"
      assert_equal "maintenance_due", match[:topic]
      assert_equal active_manager.id, match[:recipient_id]
    end

    forbidden_recipients = [ inactive_manager.id, technician.id, admin.id ]
    forbidden_vehicles = [ recent_vehicle.id, in_repair_overdue.id ]

    assert_empty enqueued_args.select { |args| forbidden_recipients.include?(args[:recipient_id]) }
    assert_empty enqueued_args.select { |args| forbidden_vehicles.include?(args.dig(:payload, :vehicle_id)) }
  end

  test "processing enqueued reminders persists processed notifications" do
    manager = create_user(role: "ops_manager")
    vehicle = create_vehicle(status: "ready")
    vehicle.update!(last_inspected_at: 95.days.ago)
    key = "maintenance-due:#{Date.current}:#{manager.id}:#{vehicle.id}"

    perform_enqueued_jobs do
      MaintenanceDueReminderJob.perform_now
    end

    notification = Notification.find_by(idempotency_key: key)
    assert_not_nil notification
    assert notification.processed_at?
    assert_equal vehicle.vin, notification.payload["vin"]
  end
end
