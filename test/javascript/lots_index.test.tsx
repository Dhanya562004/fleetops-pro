import { render, screen } from '@testing-library/react'
import LotsIndex from '../../resources/js/pages/Lots/Index'

jest.mock('@inertiajs/react', () => {
  const React = require('react')
  return {
    Link: ({ href, children, className }: { href: string; children: React.ReactNode; className?: string }) => (
      <a href={href} className={className}>
        {children}
      </a>
    ),
    router: { delete: jest.fn() },
    usePage: () => ({
      url: '/lots',
      props: {
        currentUser: { id: 1, name: 'Kavya Rao', email: 'ops@fleetops.local', role: 'ops_manager' },
        flash: {},
      },
    }),
    useForm: (initial: Record<string, string>) => {
      const [data, setDataState] = React.useState(initial)
      return {
        data,
        setData: (key: string, value: string) => setDataState((prev: Record<string, string>) => ({ ...prev, [key]: value })),
        post: jest.fn(),
        processing: false,
        errors: {},
      }
    },
  }
})

const vehicles = [
  { id: 1, vin: 'FOPIN000000000001', make: 'Tata', model: 'Nexon', year: 2024, status: 'ready', mileage: 12000, lot_id: 2 },
]

describe('LotsIndex', () => {
  it('shows a full-lot alert banner, Full badge, and disables full destination lots at capacity', () => {
    render(
      <LotsIndex
        lots={[
          { id: 1, name: 'Bengaluru Central', city: 'Bengaluru', capacity: 54, occupancy: 54, occupancy_percent: 100, at_capacity: true },
          { id: 2, name: 'Mumbai East', city: 'Mumbai', capacity: 54, occupancy: 40, occupancy_percent: 74, at_capacity: false },
        ]}
        vehicles={vehicles}
      />
    )

    expect(screen.getByRole('alert')).toHaveTextContent(
      'A lot is full. Vehicle moves into full lots are blocked until space is available.'
    )
    expect(screen.getByText('Full')).toBeInTheDocument()
    expect(screen.getByText('100%')).toBeInTheDocument()
    expect(screen.getByText('0 open spaces')).toBeInTheDocument()
    expect(screen.getByText('14 open spaces')).toBeInTheDocument()

    const fullOption = screen.getByRole('option', { name: 'Bengaluru Central / 54/54' }) as HTMLOptionElement
    const openOption = screen.getByRole('option', { name: 'Mumbai East / 40/54' }) as HTMLOptionElement
    expect(fullOption.disabled).toBe(true)
    expect(openOption.disabled).toBe(false)
  })

  it('hides the full-lot alert and Full badge when all lots have available spaces', () => {
    render(
      <LotsIndex
        lots={[
          { id: 2, name: 'Mumbai East', city: 'Mumbai', capacity: 54, occupancy: 40, occupancy_percent: 74, at_capacity: false },
        ]}
        vehicles={vehicles}
      />
    )

    expect(screen.queryByRole('alert')).not.toBeInTheDocument()
    expect(screen.queryByText('Full')).not.toBeInTheDocument()
    expect(screen.getByText('14 open spaces')).toBeInTheDocument()
  })
})
