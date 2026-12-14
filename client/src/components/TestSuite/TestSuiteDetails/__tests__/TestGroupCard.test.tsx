import React from 'react';
import { render, screen } from '@testing-library/react';
import ThemeProvider from 'components/ThemeProvider';
import { describe, expect, test } from 'vitest';

import TestGroupCard from '../TestGroupCard';
import { TestGroup } from '~/models/testSuiteModels';

describe('TestGroupCard', () => {
  test('renders simulation verification badge in header', () => {
    const tg: TestGroup = {
      id: 'card-tg',
      title: 'Card Group',
      inputs: [],
      short_id: 'cg',
      test_groups: [],
      outputs: [],
      tests: [],
      is_simulation_verification: true,
    };

    render(
      <ThemeProvider>
        <TestGroupCard runnable={tg} view="run">
          <div>child</div>
        </TestGroupCard>
      </ThemeProvider>,
    );

    expect(screen.getByText('Simulation Verification')).toBeInTheDocument();
  });

  test('renders tester-initiated exchange badge in header', () => {
    const tg: TestGroup = {
      id: 'card-tg',
      title: 'Card Group',
      inputs: [],
      short_id: 'cg',
      test_groups: [],
      outputs: [],
      tests: [],
      is_tester_initiated_exchange: true,
    };

    render(
      <ThemeProvider>
        <TestGroupCard runnable={tg} view="run">
          <div>child</div>
        </TestGroupCard>
      </ThemeProvider>,
    );

    expect(screen.getByText('Tester-Initiated Exchange')).toBeInTheDocument();
  });

  test('does not show tester-initiated exchange badge for flagged children only', () => {
    const tg: TestGroup = {
      id: 'card-inherit-tg',
      title: 'Card Group',
      inputs: [],
      short_id: 'cg',
      test_groups: [],
      outputs: [],
      tests: [
        {
          id: 'flagged-test',
          title: 'Flagged Test',
          inputs: [],
          short_id: 'ft',
          outputs: [],
          is_tester_initiated_exchange: true,
        },
      ],
    };

    render(
      <ThemeProvider>
        <TestGroupCard runnable={tg} view="run">
          <div>child</div>
        </TestGroupCard>
      </ThemeProvider>,
    );

    expect(screen.queryByText('Tester-Initiated Exchange')).not.toBeInTheDocument();
  });

  describe.each([
    { flag: 'is_attestation', label: 'Attestation' },
    { flag: 'is_visual_inspection', label: 'Visual Inspection' },
  ] as const)('$label badge', ({ flag, label }) => {
    const baseGroup: TestGroup = {
      id: 'card-tg',
      title: 'Card Group',
      inputs: [],
      short_id: 'cg',
      test_groups: [],
      outputs: [],
      tests: [],
    };

    test('renders badge in header when the group is flagged', () => {
      render(
        <ThemeProvider>
          <TestGroupCard runnable={{ ...baseGroup, [flag]: true }} view="run">
            <div>child</div>
          </TestGroupCard>
        </ThemeProvider>,
      );

      expect(screen.getByText(label)).toBeInTheDocument();
    });

    test('does not show badge for flagged children only', () => {
      const tg: TestGroup = {
        ...baseGroup,
        tests: [
          {
            id: 'flagged-test',
            title: 'Flagged Test',
            inputs: [],
            short_id: 'ft',
            outputs: [],
            [flag]: true,
          },
        ],
      };

      render(
        <ThemeProvider>
          <TestGroupCard runnable={tg} view="run">
            <div>child</div>
          </TestGroupCard>
        </ThemeProvider>,
      );

      expect(screen.queryByText(label)).not.toBeInTheDocument();
    });
  });
});
