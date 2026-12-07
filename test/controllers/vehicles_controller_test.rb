require "test_helper"

class VehiclesControllerTest < ActionDispatch::IntegrationTest
  test "signed-out user is redirected to login on vehicle endpoints and CSV export" do
    vehicle = create_vehicle

    get vehicles_path
    assert_redirected_to new_session_path

    get export_vehicles_path(format: :csv)
    assert_redirected_to new_session_path

    post vehicles_path, params: { vehicle: { vin: "FOPIN000000000123", make: "Tata", model: "Nexon", year: 2024 } }
    assert_redirected_to new_session_path

    patch vehicle_path(vehicle), params: { vehicle: { mileage: 15_000 } }
    assert_redirected_to new_session_path

    delete vehicle_path(vehicle)
    assert_redirected_to new_session_path
  end

  test "vehicle report exports filtered rows as CSV for a signed-in ops manager" do
    user = create_user
    lot = create_lot(name: "CSV Lot", capacity: 5)
    available = create_vehicle(status: "ready", lot:)
    unavailable = create_vehicle(status: "in_repair", lot:)
    post session_path, params: { email: user.email, password: "test-password" }
    assert_redirected_to root_path

    get export_vehicles_path(format: :csv, status: "ready", q: available.vin, lot_id: lot.id)

    assert_response :success
    assert_match "text/csv", response.media_type
    rows = CSV.parse(response.body, headers: true)
    assert_includes rows.map { |row| row["VIN"] }, available.vin
    refute_includes rows.map { |row| row["VIN"] }, unavailable.vin
    assert rows.all? { |row| row["Status"] == "ready" }
  end

  test "ops manager can browse, inspect, create, update, and remove vehicles" do
    manager = create_user(role: "ops_manager")
    lot_a = create_lot(name: "Ctrl Lot A", capacity: 5)
    lot_b = create_lot(name: "Ctrl Lot B", capacity: 5)
    post session_path, params: { email: manager.email, password: "test-password" }

    vin = "FOPIN#{SecureRandom.hex(6).upcase}"
    assert_difference("Vehicle.count", 1) do
      post vehicles_path, params: {
        vehicle: { vin:, make: "Tata", model: "Punch", year: 2024, status: "ready", lot_id: lot_a.id, mileage: 1_500 }
      }
    end
    assert_redirected_to vehicles_path
    vehicle = Vehicle.find_by!(vin:)

    get vehicles_path(q: vin, status: "ready", lot_id: lot_a.id, sort: "vin", direction: "asc", page: 1)
    assert_response :success
    assert_includes response.body, "Vehicles/Index"

    get vehicle_path(vehicle)
    assert_response :success
    assert_includes response.body, "Vehicles/Show"

    get new_vehicle_path
    assert_response :success
    assert_includes response.body, "Vehicles/Form"

    get edit_vehicle_path(vehicle)
    assert_response :success
    assert_includes response.body, "Vehicles/Form"

    assert_difference("Move.count", 1) do
      patch vehicle_path(vehicle), params: { vehicle: { lot_id: lot_b.id, mileage: 2_500 } }
    end
    assert_redirected_to vehicles_path
    assert_equal lot_b, vehicle.reload.lot
    assert_equal 2_500, vehicle.mileage

    deletable_vehicle = create_vehicle
    assert_difference("Vehicle.count", -1) do
      delete vehicle_path(deletable_vehicle)
    end
    assert_redirected_to vehicles_path
    assert_equal "Vehicle removed", flash[:notice]
  end

  test "creating or updating a vehicle into a full lot or with invalid data returns unprocessable entity" do
    admin = create_user(role: "admin")
    full_lot = create_lot(name: "Full Vehicle Lot", capacity: 1)
    create_vehicle(lot: full_lot)
    existing = create_vehicle
    post session_path, params: { email: admin.email, password: "test-password" }

    assert_no_difference("Vehicle.count") do
      post vehicles_path, params: {
        vehicle: { vin: "SHORT", make: "Tata", model: "Nexon", year: 2024, status: "ready" }
      }
    end
    assert_response :unprocessable_entity

    assert_no_difference("Vehicle.count") do
      post vehicles_path, params: {
        vehicle: { vin: "FOPIN#{SecureRandom.hex(6).upcase}", make: "Tata", model: "Nexon", year: 2024, status: "ready", lot_id: full_lot.id }
      }
    end
    assert_response :unprocessable_entity
    assert_includes response.body, "at capacity"

    patch vehicle_path(existing), params: { vehicle: { vin: "BAD" } }
    assert_response :unprocessable_entity

    patch vehicle_path(existing), params: { vehicle: { lot_id: full_lot.id } }
    assert_response :unprocessable_entity
    assert_includes response.body, "at capacity"
  end

  test "deleting a vehicle with maintenance tickets fails gracefully with alert" do
    manager = create_user(role: "ops_manager")
    vehicle = create_vehicle
    create_ticket(vehicle:)
    post session_path, params: { email: manager.email, password: "test-password" }

    assert_no_difference("Vehicle.count") do
      delete vehicle_path(vehicle)
    end
    assert_redirected_to vehicles_path
    assert_predicate flash[:alert], :present?
  end

  test "technicians cannot create, update, or delete vehicle records" do
    technician = create_user(role: "technician")
    vehicle = create_vehicle
    post session_path, params: { email: technician.email, password: "test-password" }
    assert_redirected_to root_path

    vin = "FOPIN#{SecureRandom.hex(6).upcase}"
    assert_no_difference("Vehicle.count") do
      post vehicles_path, params: { vehicle: { vin:, make: "Tata", model: "Nexon", year: 2024 } }
    end
    assert_response :forbidden

    patch vehicle_path(vehicle), params: { vehicle: { mileage: 99_999 } }
    assert_response :forbidden
    assert_not_equal 99_999, vehicle.reload.mileage

    assert_no_difference("Vehicle.count") do
      delete vehicle_path(vehicle)
    end
    assert_response :forbidden
  end
end
