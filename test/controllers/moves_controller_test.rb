require "test_helper"

class MovesControllerTest < ActionDispatch::IntegrationTest
  test "signed-out user is redirected to login when creating a move" do
    destination = create_lot(name: "SignedOut Dest", capacity: 3)
    vehicle = create_vehicle

    assert_no_difference("Move.count") do
      post lot_moves_path(destination), params: { vehicle_id: vehicle.id, reason: "Unauthorized" }
    end

    assert_redirected_to new_session_path
  end

  test "technician is forbidden from moving vehicles between lots" do
    technician = create_user(role: "technician")
    source = create_lot(name: "Tech Source", capacity: 3)
    destination = create_lot(name: "Tech Dest", capacity: 3)
    vehicle = create_vehicle(lot: source)

    post session_path, params: { email: technician.email, password: "test-password" }

    assert_no_difference("Move.count") do
      post lot_moves_path(destination), params: { vehicle_id: vehicle.id, reason: "Attempt by technician" }
    end

    assert_response :forbidden
    assert_equal source, vehicle.reload.lot
  end

  test "ops manager and admin can move a vehicle between lots" do
    %w[ops_manager admin].each do |role|
      actor = create_user(role:)
      source = create_lot(name: "Source #{role}", capacity: 3)
      destination = create_lot(name: "Dest #{role}", capacity: 3)
      vehicle = create_vehicle(lot: source)

      post session_path, params: { email: actor.email, password: "test-password" }

      assert_difference("Move.count", 1) do
        post lot_moves_path(destination), params: { vehicle_id: vehicle.id, reason: "Rebalance #{role}" }
      end

      assert_redirected_to lots_path
      assert_equal "Vehicle moved to #{destination.name}", flash[:notice]
      assert_equal destination, vehicle.reload.lot

      delete session_path
    end
  end

  test "moving into a full lot redirects with capacity alert and leaves vehicle unchanged" do
    manager = create_user(role: "ops_manager")
    source = create_lot(name: "Open Source", capacity: 3)
    full_lot = create_lot(name: "Full Dest", capacity: 1)
    create_vehicle(lot: full_lot)
    vehicle = create_vehicle(lot: source)

    post session_path, params: { email: manager.email, password: "test-password" }

    assert_no_difference("Move.count") do
      post lot_moves_path(full_lot), params: { vehicle_id: vehicle.id, reason: "Overflow attempt" }
    end

    assert_redirected_to lots_path
    assert_match(/at capacity/, flash[:alert])
    assert_equal source, vehicle.reload.lot
  end

  test "moving a vehicle to its current lot redirects with invalid move alert" do
    manager = create_user(role: "ops_manager")
    lot = create_lot(name: "Same Lot", capacity: 3)
    vehicle = create_vehicle(lot:)

    post session_path, params: { email: manager.email, password: "test-password" }

    assert_no_difference("Move.count") do
      post lot_moves_path(lot), params: { vehicle_id: vehicle.id, reason: "Same lot" }
    end

    assert_redirected_to lots_path
    assert_equal "Vehicle is already at this lot", flash[:alert]
  end

  test "moving a missing vehicle returns not found" do
    manager = create_user(role: "ops_manager")
    lot = create_lot(name: "Missing Vehicle Lot", capacity: 3)
    post session_path, params: { email: manager.email, password: "test-password" }

    post lot_moves_path(lot), params: { vehicle_id: -1, reason: "Missing" }

    assert_response :not_found
  end
end
