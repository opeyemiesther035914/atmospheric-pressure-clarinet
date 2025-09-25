# Atmospheric Pressure Clarinet

A decentralized atmospheric pressure monitoring and data management system built on the Stacks blockchain using Clarity smart contracts.

## Overview

The Atmospheric Pressure Clarinet project provides a robust, transparent, and decentralized solution for monitoring, recording, and managing atmospheric pressure data. This system enables weather stations, IoT devices, and meteorological organizations to store atmospheric pressure readings on the blockchain, ensuring data integrity and accessibility.

## Features

### Core Functionality
- **Pressure Data Recording**: Store atmospheric pressure readings with timestamps and location data
- **Data Validation**: Implement range checks and data integrity validation for pressure measurements
- **Multi-Source Support**: Allow multiple authorized weather stations to contribute data
- **Historical Data Access**: Query historical pressure data for analysis and forecasting
- **Data Verification**: Verify data authenticity and source authorization

### Smart Contract Architecture
- **Pressure Registry Contract**: Manages atmospheric pressure data storage and retrieval
- **Station Management Contract**: Handles weather station registration and authorization

## Smart Contracts

### 1. Pressure Registry (`pressure-registry.clar`)
Manages the core functionality of storing and retrieving atmospheric pressure data.

**Key Functions:**
- `record-pressure`: Store new pressure readings
- `get-pressure-data`: Retrieve pressure data by ID
- `get-latest-pressure`: Get the most recent pressure reading
- `get-pressure-history`: Query historical pressure data

### 2. Station Manager (`station-manager.clar`)
Handles weather station registration and manages authorized data sources.

**Key Functions:**
- `register-station`: Register a new weather station
- `authorize-station`: Authorize a station to submit data
- `get-station-info`: Retrieve station information
- `is-authorized`: Check if a station is authorized

## Data Structure

### Pressure Reading
```clarity
{
  id: uint,
  station-id: principal,
  pressure: uint,        ; Pressure in pascals (multiplied by 100 for precision)
  temperature: int,      ; Temperature in celsius (multiplied by 10 for precision)
  humidity: uint,        ; Humidity percentage (multiplied by 10 for precision)
  timestamp: uint,       ; Block height when recorded
  location-lat: int,     ; Latitude (multiplied by 1000000 for precision)
  location-lon: int,     ; Longitude (multiplied by 1000000 for precision)
  verified: bool
}
```

### Weather Station
```clarity
{
  id: principal,
  name: (string-ascii 50),
  location: (string-ascii 100),
  authorized: bool,
  registered-at: uint,
  total-readings: uint
}
```

## Usage

### For Weather Stations

1. **Register Station**: Call `register-station` with station details
2. **Get Authorization**: Request authorization from contract owner
3. **Submit Data**: Use `record-pressure` to submit atmospheric pressure readings

### For Data Consumers

1. **Query Latest Data**: Use `get-latest-pressure` for current conditions
2. **Historical Analysis**: Use `get-pressure-history` for trend analysis
3. **Station Information**: Use `get-station-info` to verify data sources

## Deployment

### Prerequisites
- Clarinet CLI installed
- Node.js and npm for testing
- Stacks wallet for deployment

### Local Development
```bash
# Clone the repository
git clone <repository-url>
cd atmospheric-pressure-clarinet

# Install dependencies
npm install

# Run tests
npm test

# Check contracts
clarinet check

# Deploy locally
clarinet integrate
```

## Testing

The project includes comprehensive tests for both smart contracts:
- Unit tests for individual functions
- Integration tests for contract interactions
- Edge case testing for data validation
- Performance testing for large datasets

Run tests with:
```bash
npm test
```

## Data Precision

To maintain precision while working with Clarity's integer types:
- Pressure values are stored in pascals × 100 (e.g., 101325 Pa = 10132500)
- Temperature values are stored in Celsius × 10 (e.g., 23.5°C = 235)
- Humidity values are stored as percentage × 10 (e.g., 65.3% = 653)
- Coordinates are stored as decimal degrees × 1,000,000

## Security Considerations

- Only authorized stations can submit pressure data
- Data validation prevents extreme or invalid readings
- Contract ownership is protected with appropriate access controls
- All data submissions are permanently recorded on the blockchain

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add comprehensive tests
5. Submit a pull request

## License

MIT License - see LICENSE file for details

## Roadmap

- [ ] Add weather alerts based on pressure changes
- [ ] Implement data aggregation functions
- [ ] Add support for additional meteorological data
- [ ] Create web interface for data visualization
- [ ] Add API endpoints for third-party integrations

## Support

For questions, issues, or contributions, please open an issue on GitHub or contact the development team.

---

Built with ❤️ for the decentralized weather monitoring community.