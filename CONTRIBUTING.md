# Contributing to StreamHub

Thank you for your interest in contributing to StreamHub! This document outlines the guidelines and process for contributing to this project.

## Code Ownership

This project is owned and maintained by Aniket (aniket-r2Dev2). By contributing to this project, you agree that:

1. **Contributor Licensing**: All contributions are made under the same MIT License
2. **Copyright Assignment**: Contributors retain copyright to their individual contributions
3. **Pull Request Agreement**: By submitting a pull request, you grant permission to include your contribution under the project's MIT License
4. **Code of Conduct**: Contributors must follow respectful and constructive communication

## How to Contribute

1. Fork the repository
2. Create a feature branch: `git checkout -b feature/your-feature-name`
3. Make your changes and add tests if applicable
4. Ensure your code follows the project's coding standards
5. Commit your changes: `git commit -m 'Add some feature'`
6. Push to your branch: `git push origin feature/your-feature-name`
7. Submit a pull request with a clear description of your changes

## What We Accept

- Bug fixes
- New features that align with the project vision
- Documentation improvements
- Performance optimizations
- Accessibility enhancements
- Test coverage improvements

## Development Guidelines

### Code Style
- Follow Swift and SwiftUI best practices
- Use meaningful variable and function names
- Add comments for complex logic
- Maintain consistent indentation (4 spaces)

### Testing
- Write unit tests for new features
- Ensure existing tests pass
- Test on multiple macOS versions when possible

### Documentation
- Update README.md if adding new features
- Document public APIs and complex functions
- Include usage examples where helpful

## Review Process

- All pull requests will be reviewed by the project maintainer
- Changes may be requested before merging
- The maintainer reserves the right to accept or decline any contribution
- Credit will be given to all contributors in the project documentation

## Getting Help

If you have questions about contributing:
- Open an issue for discussion
- Check existing issues and pull requests
- Review the project's README for context

## Code of Conduct

### Our Pledge

We are committed to making participation in this project a harassment-free experience for everyone, regardless of age, body size, disability, ethnicity, gender identity and expression, level of experience, nationality, personal appearance, race, religion, or sexual identity and orientation.

### Expected Behavior

- Use welcoming and inclusive language
- Be respectful of differing viewpoints and experiences
- Gracefully accept constructive criticism
- Focus on what is best for the community
- Show empathy towards other community members

### Unacceptable Behavior

- Trolling, insulting/derogatory comments, and personal attacks
- Public or private harassment
- Publishing others' private information without explicit permission
- Other conduct which could reasonably be considered inappropriate in a professional setting

## License

This licensing model ensures that:
- The original author (Aniket) maintains ownership and control over the project direction
- Contributors can freely use their own contributions in other projects
- The community can benefit from improvements and bug fixes
- Commercial use is permitted while maintaining open-source principles

By contributing to StreamHub, you agree to abide by these guidelines and help maintain a positive, collaborative environment for all contributors.
## Copy style

Do not use em dashes (U+2014) in app UI, accessibility labels, documentation, issue or PR copy, or commit messages. Prefer ordinary punctuation or a spaced hyphen. Use `uiDisplay` for externally supplied titles, descriptions, labels and errors shown by native views. Preserve source strings in data storage, queries, URLs, editable input and backups. The app does not rewrite third-party websites or system UI. Run `python3 scripts/check_ui_copy.py` before submitting changes. The code-point escape is reserved for the display normalizer and regression fixtures.
