import React from 'react';
import { render, screen, fireEvent } from '@testing-library/react';
import ThemeProvider from 'components/ThemeProvider';
import { describe, expect, test } from 'vitest';

import VisualInspectionBadge from '../VisualInspectionBadge';

describe('The VisualInspectionBadge component', () => {
  test('it renders the badge with correct label', () => {
    render(
      <ThemeProvider>
        <VisualInspectionBadge />
      </ThemeProvider>,
    );

    const badge = screen.getByText('Visual Inspection');
    expect(badge).not.toBeNull();
  });

  test('it renders with an eye icon', () => {
    const { container } = render(
      <ThemeProvider>
        <VisualInspectionBadge />
      </ThemeProvider>,
    );

    const icon = container.querySelector('.MuiChip-icon');
    expect(icon).not.toBeNull();
  });

  test('it renders the tooltip with the correct text', async () => {
    render(
      <ThemeProvider>
        <VisualInspectionBadge />
      </ThemeProvider>,
    );

    const chip = screen.getByText('Visual Inspection').closest('.MuiChip-root') as Element;
    fireEvent.mouseOver(chip);

    const tooltip = await screen.findByText(
      'The tester will be asked to visually inspect the tested system and confirm behavior that Inferno cannot independently verify.',
    );
    expect(tooltip).not.toBeNull();
  });
});
