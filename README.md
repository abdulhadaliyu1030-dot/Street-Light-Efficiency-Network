# Street Light Efficiency Network

A blockchain-based smart street lighting management system built on the Stacks blockchain using Clarity smart contracts. This decentralized platform enables municipalities and utilities to optimize street lighting operations through automated monitoring, repair dispatching, energy credit allocation, and environmental compliance tracking.

## Overview

The Street Light Efficiency Network transforms traditional street lighting infrastructure into an intelligent, transparent, and incentive-driven system. By leveraging blockchain technology, the platform provides immutable records of lighting assets, real-time energy consumption tracking, automated maintenance workflows, and rewards for energy efficiency and environmental compliance.

## System Architecture

The platform consists of five interconnected smart contracts that work together to create a comprehensive street lighting management ecosystem:

### 1. Light Asset Registry
The foundational contract that maintains a complete inventory of all street lighting fixtures in the network. Each light fixture is registered with detailed specifications including:
- Bulb type and wattage
- Control system capabilities
- Installation date and location
- Maintenance history

### 2. Consumption Oracle
Monitors and records energy consumption data from smart controllers deployed across the lighting network. This contract:
- Tracks real-time energy usage patterns
- Records adaptive dimming behaviors
- Calculates efficiency metrics
- Provides data for energy credit calculations

### 3. Outage Repair Dispatcher
Automates the maintenance workflow by detecting lighting failures and generating repair tickets. Key features include:
- Dark-spot detection through sensor data
- Citizen report integration
- Automated ticket generation
- Repair tracking and verification

### 4. Energy Savings Credits
Incentivizes efficiency improvements by distributing tradable credits based on energy savings achieved through:
- LED conversion programs
- Smart control implementations
- Optimized dimming schedules
- Overall consumption reduction

### 5. Dark Sky Compliance Bounties
Promotes environmental responsibility by rewarding participants who:
- Audit light pollution levels
- Verify fixture shielding compliance
- Report non-compliant installations
- Contribute to dark sky preservation efforts

## Key Benefits

**For Municipalities:**
- Transparent asset management
- Automated maintenance workflows
- Reduced energy costs
- Environmental compliance tracking

**For Utilities:**
- Real-time consumption monitoring
- Predictive maintenance capabilities
- Efficiency incentive programs
- Grid optimization insights

**For Citizens:**
- Improved public safety through reliable lighting
- Reduced light pollution
- Participation incentives
- Transparent government operations

**For the Environment:**
- Reduced energy consumption
- Minimized light pollution
- Dark sky preservation
- Carbon footprint reduction

## Technical Stack

- **Blockchain:** Stacks (Bitcoin Layer 2)
- **Smart Contract Language:** Clarity
- **Development Framework:** Clarinet
- **Testing:** Vitest with Clarinet SDK

## Contract Features

All contracts are designed with:
- Read-only functions for data queries
- Public functions for state changes
- Proper authorization controls
- Event emission for transparency
- Error handling for robustness

## Getting Started

### Prerequisites
- Clarinet installed ([Installation Guide](https://docs.hiro.so/clarinet/installation))
- Node.js and npm
- Git

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd Street-Light-Efficiency-Network

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
npm test
```

## Development

### Adding New Features
1. Create a new branch from `development`
2. Implement changes in the contract files
3. Run `clarinet check` to verify syntax
4. Write tests for new functionality
5. Submit a pull request to `development`

### Testing
```bash
# Run all tests
npm test

# Run specific contract tests
npm test -- light-asset-registry
```

## Contributing

Contributions are welcome! Please follow these guidelines:
1. Fork the repository
2. Create a feature branch
3. Make your changes with clear commit messages
4. Ensure all tests pass
5. Submit a pull request with a detailed description

## Use Cases

### Smart City Integration
Integrate with existing smart city infrastructure for comprehensive urban management.

### Energy Trading
Enable peer-to-peer trading of energy savings credits between municipalities.

### Insurance Integration
Provide verifiable maintenance records for insurance claims and risk assessment.

### Citizen Engagement
Allow residents to report outages and receive rewards for environmental compliance audits.

## Future Enhancements

- Integration with IoT sensors for real-time monitoring
- Machine learning for predictive maintenance
- Mobile app for citizen reporting
- Dashboard for visualization and analytics
- Cross-chain compatibility for broader adoption

## License

This project is open source and available under the MIT License.

## Support

For questions, issues, or contributions, please open an issue on GitHub or contact the development team.

## Acknowledgments

Built with Clarity on the Stacks blockchain, leveraging Bitcoin's security for municipal infrastructure management.
