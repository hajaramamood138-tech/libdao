# 🗂️ Village Knowledge Vault - KnowledgeX

A decentralized system for preserving and managing traditional knowledge, local practices, and cultural wisdom built on the Stacks blockchain using Clarity smart contracts.

## 🌟 Overview

The Village Knowledge Vault is a specialized component of LibDAO designed to store, validate, and preserve traditional knowledge from communities worldwide. It provides a secure, community-governed platform for cultural preservation with proper attribution, validation mechanisms, and access controls.

## 🎯 Key Features

### 📚 Knowledge Management
- **Knowledge Contribution**: Community members can submit traditional practices, stories, recipes, and cultural knowledge
- **Multi-Category Support**: Agriculture, traditional medicine, crafts, oral traditions, ceremonies, cooking, environmental knowledge, and social practices
- **Preservation Priority**: 1-5 scale rating system to identify endangered knowledge
- **Versioning System**: Track changes and updates to knowledge entries over time
- **Multi-language Support**: Translation system to preserve knowledge in multiple languages

### 👥 Community Governance
- **Knowledge Keepers**: Registered community members who contribute and maintain knowledge
- **Elder Council**: Experienced members who provide validation and governance oversight
- **Validation System**: Community-driven verification process for knowledge authenticity
- **Reputation System**: Merit-based system rewarding quality contributions and validations

### 🔐 Access Control & Economics
- **Tiered Access**: Public, restricted, and sacred knowledge levels
- **Fee Structure**: Economic incentives for contributors and validators
- **Cultural Collections**: Curated groups of related knowledge items
- **Integration**: Seamless connection with LibDAO's existing library and governance systems

## 🏗️ Architecture

### Smart Contracts
- **village-knowledge-vault.clar**: Main contract handling all knowledge vault functionality
- **Integration**: Built to work with existing LibDAO contracts (library-resources, dao-governance)

### Data Structures

#### Knowledge Keepers
```clarity
{
  total-contributions: uint,
  validated-contributions: uint,
  reputation-score: uint,
  specializations: (list 5 (string-ascii 30)),
  is-elder: bool,
  is-validator: bool,
  keeper-since: uint,
  cultural-background: (string-ascii 50),
  location: (string-ascii 50),
  is-active: bool
}
```

#### Traditional Knowledge
```clarity
{
  title: (string-ascii 100),
  description: (string-ascii 500),
  category: (string-ascii 30),
  knowledge-type: (string-ascii 20),
  content-hash: (string-ascii 64),
  contributor: principal,
  cultural-origin: (string-ascii 50),
  geographic-region: (string-ascii 50),
  language: (string-ascii 20),
  access-level: (string-ascii 20),
  validation-status: (string-ascii 20),
  preservation-priority: uint,
  is-endangered: bool,
  tags: (list 10 (string-ascii 20))
}
```

## 🚀 Getting Started

### Prerequisites
- Stacks wallet
- LibDAO membership (registered in library-resources contract)
- STX tokens for transaction fees

### 1. Register as Knowledge Keeper
```clarity
(contract-call? .village-knowledge-vault register-knowledge-keeper
  "Maasai"                    ;; Cultural background
  "Kenya"                     ;; Location
  (list "traditional-medicine" "agriculture")  ;; Specializations
)
```

### 2. Contribute Knowledge
```clarity
(contract-call? .village-knowledge-vault contribute-knowledge
  "Traditional Herbal Medicine for Malaria"   ;; Title
  "Ancient remedy using local herbs..."       ;; Description
  "traditional-medicine"                       ;; Category
  "practice"                                   ;; Knowledge type
  "QmXoypizjW3WknFiJnKLwHCnL72vedxjQkDDP1mXWo6uco"  ;; Content hash (IPFS)
  "Maasai"                                     ;; Cultural origin
  "Kenya"                                      ;; Geographic region
  "Swahili"                                    ;; Language
  "public"                                     ;; Access level
  u4                                           ;; Preservation priority (1-5)
  (list "malaria" "herbs" "healing")          ;; Tags
)
```

### 3. Validate Knowledge (for Validators/Elders)
```clarity
(contract-call? .village-knowledge-vault validate-knowledge
  u1                          ;; Knowledge ID
  "accuracy"                  ;; Validation type
  true                        ;; Approved
  "Accurate traditional knowledge"  ;; Notes
  "traditional-medicine"      ;; Validator expertise
)
```

### 4. Access Knowledge
```clarity
(contract-call? .village-knowledge-vault access-knowledge
  u1                          ;; Knowledge ID
  "Educational research"      ;; Access purpose
)
```

## 📊 Knowledge Categories

1. **Agriculture** (`agriculture`)
   - Farming techniques
   - Crop rotation practices
   - Soil management
   - Seasonal calendars

2. **Traditional Medicine** (`traditional-medicine`)
   - Herbal remedies
   - Healing practices
   - Diagnostic methods
   - Preventive care

3. **Crafts & Skills** (`crafts-skills`)
   - Traditional crafts
   - Tool making
   - Construction techniques
   - Artistic practices

4. **Oral Traditions** (`oral-traditions`)
   - Stories and legends
   - Historical accounts
   - Moral teachings
   - Cultural narratives

5. **Ceremonies & Rituals** (`ceremonies-rituals`)
   - Cultural ceremonies
   - Spiritual practices
   - Rites of passage
   - Seasonal celebrations

6. **Cooking & Recipes** (`cooking-recipes`)
   - Traditional recipes
   - Food preparation
   - Preservation methods
   - Nutritional knowledge

7. **Environmental Knowledge** (`environmental-knowledge`)
   - Weather patterns
   - Natural resource management
   - Conservation practices
   - Ecological wisdom

8. **Social Practices** (`social-practices`)
   - Governance systems
   - Conflict resolution
   - Community organization
   - Social customs

## 🏛️ Governance Structure

### Elder Council
- **Appointment**: Contract owner appoints elders based on reputation (≥500)
- **Responsibilities**: High-level validation, dispute resolution, policy guidance
- **Benefits**: Enhanced validation weight, higher rewards, community recognition

### Validation Process
1. **Submission**: Knowledge keeper contributes knowledge (status: "pending")
2. **Community Review**: Validators examine content for accuracy and authenticity
3. **Validation**: Requires 3 regular validations OR 2 elder validations
4. **Status Update**: Changes to "validated" when threshold is met
5. **Access**: Only validated knowledge can be accessed by the community

### Reputation System
- **Initial Score**: 10 points for new keepers
- **Contribution Rewards**: +5 points per knowledge contribution
- **Validation Rewards**: +2-3 points per validation performed
- **Elder Status**: Requires 500+ reputation points
- **Validator Status**: Requires 100+ reputation points or elder appointment

## 💰 Economic Model

### Rewards Structure
- **Knowledge Contribution**: 25 LIB tokens
- **Standard Validation**: 10 LIB tokens
- **Elder Validation**: 15 LIB tokens
- **Translation Work**: 15 LIB tokens
- **Translation Verification**: 8 LIB tokens

### Access Fees
- **Public Knowledge**: Free
- **Restricted Knowledge**: 5 LIB tokens (reduced for high-reputation members)
- **Sacred Knowledge**: 10 LIB tokens (elder approval required)

## 🌍 Cultural Preservation Features

### Multi-language Support
- Original language preservation
- Community translations
- Quality verification system
- Translation versioning

### Preservation Priority Scale
1. **Low Priority**: General knowledge
2. **Medium Priority**: Useful traditional practices
3. **Standard Priority**: Important cultural knowledge
4. **High Priority**: Rare or declining practices
5. **Critical Priority**: Endangered knowledge (marked for urgent preservation)

### Cultural Collections
- Curated thematic collections
- Community-specific knowledge groups
- Cross-cultural comparison opportunities
- Educational resource organization

## 🧪 Testing

Run the comprehensive test suite:

```bash
clarinet test
```

Key test areas:
- Knowledge keeper registration
- Knowledge contribution and validation
- Elder council management
- Translation system
- Access control and fees
- Cultural collections
- Integration with LibDAO systems

## 🔮 Future Roadmap

### Phase 1 (Current)
- ✅ Core knowledge management system
- ✅ Validation and governance framework
- ✅ Basic economic incentives
- ✅ Multi-language support

### Phase 2 (Planned)
- 📱 Mobile app for field data collection
- 🎥 Multimedia content support (video, audio)
- 🔍 Advanced search and discovery features
- 🌐 Cross-chain knowledge sharing

### Phase 3 (Future)
- 🤖 AI-powered knowledge verification
- 📊 Impact measurement and reporting
- 🎓 Educational pathway integration
- 🌍 Global cultural exchange programs

## 🤝 Contributing

We welcome contributions to improve the Village Knowledge Vault:

1. **Knowledge Contributions**: Share traditional knowledge from your community
2. **Validation**: Help verify submitted knowledge for authenticity
3. **Translation**: Translate knowledge into additional languages
4. **Development**: Contribute to smart contract improvements
5. **Documentation**: Help improve guides and documentation

## 📄 License

This project is part of LibDAO and follows the same open-source licensing model.

## 🙏 Acknowledgments

The Village Knowledge Vault is built with respect for indigenous and traditional knowledge holders worldwide. We acknowledge that traditional knowledge belongs to communities and aim to provide a platform that honors these origins while ensuring knowledge preservation for future generations.

---

**🌱 "Preserving wisdom, nurturing culture, building bridges across generations."**

For technical support or questions, please engage with the LibDAO community through our governance channels.