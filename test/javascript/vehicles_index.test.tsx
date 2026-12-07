import { fireEvent, render, screen } from '@testing-library/react'
import VehiclesIndex from '../../resources/js/pages/Vehicles/Index'
import type { Lot, Vehicle } from '../../resources/js/types'

const mockRouterGet = jest.fn()

jest.mock('@inertiajs/react', () => ({
  Link: ({ href, children, className }: { href: string; children: React.ReactNode; className?: string }) => (
    <a href={href} className={className}>
      {children}
    </a>
  ),
  router: {
    get: (...args: unknown[]) => mockRouterGet(...args),
    delete: jest.fn(),
  },
  usePage: () => ({
    url: '/vehicles',
    props: {
      currentUser: { id: 1, name: 'Kavya Rao', email: 'ops@fleetops.local', role: 'ops_manager' },
      flash: {},
    },
  }),
}))

const lots: Lot[] = [
  { id: 1, name: 'Bengaluru Central', city: 'Bengaluru', capacity: 54 },
  { id: 2, name: 'Mumbai East', city: 'Mumbai', capacity: 54 },
]

const vehicles: Vehicle[] = [
  { id: 10, vin: 'FOPIN000000000001', make: 'Tata', model: 'Nexon', year: 2024, status: 'ready', mileage: 12450, lot_id: 1, lot: lots[0] },
  { id: 11, vin: 'FOPIN000000000002', make: 'Mahindra', model: 'XUV300', year: 2023, status: 'awaiting_parts', mileage: 28100, lot_id: 2, lot: lots[1] },
  { id: 12, vin: 'FOPIN000000000003', make: 'Hyundai', model: 'Creta', year: 2022, status: 'in_repair', mileage: 41200, lot_id: null, lot: null },
]

describe('VehiclesIndex', () => {
  beforeEach(() => {
    mockRouterGet.mockClear()
  })

  it('renders vehicle rows, lot assignments, and status badges', () => {
    render(<VehiclesIndex vehicles={vehicles} lots={lots} filters={{}} total={3} page={1} />)

    expect(screen.getByText('FOPIN000000000001')).toBeInTheDocument()
    expect(screen.getByText('2024 Tata Nexon')).toBeInTheDocument()
    expect(screen.getByText('FOPIN000000000002')).toBeInTheDocument()
    expect(screen.getByText('2023 Mahindra XUV300')).toBeInTheDocument()
    expect(screen.getByText('Unassigned')).toBeInTheDocument()

    expect(screen.getByText('ready', { selector: 'span' })).toBeInTheDocument()
    expect(screen.getByText('awaiting parts', { selector: 'span' })).toBeInTheDocument()
    expect(screen.getByText('in repair', { selector: 'span' })).toBeInTheDocument()
  })

  it('triggers status filtering and updates displayed rows when filtered props arrive', () => {
    const { rerender } = render(<VehiclesIndex vehicles={vehicles} lots={lots} filters={{}} total={3} page={1} />)

    const statusSelect = screen.getByLabelText('Filter by status')
    fireEvent.change(statusSelect, { target: { value: 'awaiting_parts' } })

    expect(mockRouterGet).toHaveBeenCalledWith(
      '/vehicles',
      { status: 'awaiting_parts', page: '1' },
      { preserveState: true, replace: true }
    )

    const filtered = vehicles.filter((v) => v.status === 'awaiting_parts')
    rerender(<VehiclesIndex vehicles={filtered} lots={lots} filters={{ status: 'awaiting_parts' }} total={1} page={1} />)

    expect(screen.getByText('FOPIN000000000002')).toBeInTheDocument()
    expect(screen.queryByText('FOPIN000000000001')).not.toBeInTheDocument()
    expect(screen.queryByText('FOPIN000000000003')).not.toBeInTheDocument()
    expect(screen.getByText('Showing 1 of 1')).toBeInTheDocument()

    rerender(<VehiclesIndex vehicles={[]} lots={lots} filters={{ status: 'out_of_service' }} total={0} page={1} />)
    expect(screen.getByText('No vehicles match these filters')).toBeInTheDocument()
  })
})
