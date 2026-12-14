import React, { FC } from 'react';
import {
  Box,
  Button,
  Dialog,
  DialogActions,
  DialogContent,
  DialogTitle,
  Divider,
  Paper,
  Table,
  TableBody,
  TableCell,
  TableContainer,
  TableRow,
  Typography,
} from '@mui/material';
import ResultIcon from '~/components/TestSuite/TestSuiteDetails/ResultIcon';
import SimulationVerificationBadge from '~/components/TestSuite/TestSuiteDetails/TestListItem/SimulationVerificationBadge';
import AttestationBadge from '~/components/TestSuite/TestSuiteDetails/TestListItem/AttestationBadge';
import VisualInspectionBadge from '~/components/TestSuite/TestSuiteDetails/TestListItem/VisualInspectionBadge';
import TesterInitiatedExchangeBadge from '~/components/TestSuite/TestSuiteDetails/TestListItem/TesterInitiatedExchangeBadge';
import lightTheme from '~/styles/theme';

export interface HelpModalProps {
  modalVisible: boolean;
  hideModal: () => void;
}

interface IconLegendRow {
  icon: string;
  label: string;
  description: string;
  optional?: boolean;
  pending?: boolean;
}

interface BadgeLegendRow {
  badge: React.ReactNode;
  label: string;
  description: string;
}

const HelpModal: FC<HelpModalProps> = ({ hideModal, modalVisible }) => {
  const iconLegend: IconLegendRow[] = [
    {
      icon: 'pass',
      label: 'Pass',
      description: 'A test passed',
    },
    {
      icon: 'pass',
      label: 'Pass - optional test',
      description: 'An optional test passed',
      optional: true,
    },
    {
      icon: 'fail',
      label: 'Fail',
      description: 'A test failed',
    },
    {
      icon: 'fail',
      label: 'Fail - optional test',
      description: 'An optional test failed - this will not affect overall count of passed tests',
      optional: true,
    },
    {
      icon: 'cancel',
      label: 'Cancel',
      description: 'Test was cancelled',
    },
    {
      icon: 'error',
      label: 'Error',
      description: 'An error occurred while running test',
    },
    {
      icon: 'skip',
      label: 'Skip',
      description: 'A test was skipped',
    },
    {
      icon: 'omit',
      label: 'Omit',
      description: 'A test was omitted and does not affect passed or failed scores',
    },
    {
      icon: 'wait',
      label: 'Wait',
      description: 'A test is waiting for user interaction',
    },
    {
      icon: 'pending',
      label: 'Pending',
      description: 'A test is being run',
      pending: true,
    },
    {
      icon: 'no result',
      label: 'No Result',
      description: 'A test has not been run',
    },
  ];

  const badgeLegend: BadgeLegendRow[] = [
    {
      badge: <AttestationBadge />,
      label: 'Attestation',
      description:
        'Inferno cannot independently verify the required behavior and will ask the tester to confirm ' +
        'that the tested system exhibits it. Evidence supporting the attestation is not ' +
        'required or expected. Inferno may pause execution and wait for confirmation.',
    },
    {
      badge: <VisualInspectionBadge />,
      label: 'Visual Inspection',
      description:
        'Inferno cannot independently verify the required behavior and will ask the tester to visually ' +
        'inspect the tested system and report whether it behaves as expected. ' +
        'Inferno will pause execution and wait for confirmation.',
    },
    {
      badge: <TesterInitiatedExchangeBadge />,
      label: 'Tester-Initiated Exchange',
      description:
        'Inferno will ask the tester to trigger requests to Inferno from within the tested system. ' +
        'Inferno will pause execution and wait while the tester uses the tested system to send the requests.',
    },
    {
      badge: <SimulationVerificationBadge />,
      label: 'Simulation Verification',
      description:
        "The test verifies the behavior of Inferno's simulation rather than the tested system. " +
        'No additional tester actions are required.',
    },
  ];

  return (
    <Dialog
      open={modalVisible}
      fullWidth={true}
      maxWidth="md"
      onClose={hideModal}
      data-testid="HelpModal"
      onKeyDown={(e) => e.stopPropagation()}
    >
      <DialogTitle>Help</DialogTitle>
      <Divider />
      <DialogContent>
        <Box pb={3}>
          <Typography component="h3" fontWeight="bold" sx={{ mb: 2 }}>
            Test Icon Legend
          </Typography>
          <TableContainer component={Paper} elevation={0}>
            <Table size="small" aria-label="icon legend">
              <TableBody>
                {iconLegend.map((row) => (
                  <TableRow
                    key={row.label}
                    sx={{ borderTop: `1px solid ${lightTheme.palette.common.grayLight}` }}
                  >
                    <TableCell
                      sx={{
                        display: 'flex',
                        alignItems: 'center',
                        fontWeight: 'bold',
                        borderBottom: 0,
                      }}
                    >
                      <ResultIcon
                        result={
                          // Since we only need the icon appearance, the other required fields
                          // here are unnecessary
                          {
                            id: row.icon,
                            result: row.icon,
                            test_run_id: '',
                            test_session_id: '',
                            updated_at: '',
                            outputs: [],
                            optional: row.optional,
                          }
                        }
                        isRunning={row.pending}
                      />
                      <Box px={1}>{row.label}</Box>
                    </TableCell>
                    <TableCell sx={{ borderBottom: 0 }}>{row.description}</TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </TableContainer>
        </Box>
        <Box pb={3}>
          <Typography component="h3" fontWeight="bold" sx={{ mb: 1 }}>
            Test Badge Legend
          </Typography>
          <Typography variant="body2" sx={{ mb: 2 }}>
            Badges on tests and groups provide additional context, such as identifying groups and
            tests that need additional actions or input from the tester during execution.
          </Typography>
          <TableContainer component={Paper} elevation={0}>
            <Table size="small" aria-label="badge legend">
              <TableBody>
                {badgeLegend.map((row) => (
                  <TableRow
                    key={row.label}
                    sx={{ borderTop: `1px solid ${lightTheme.palette.common.grayLight}` }}
                  >
                    <TableCell sx={{ whiteSpace: 'nowrap', borderBottom: 0 }}>
                      {row.badge}
                    </TableCell>
                    <TableCell sx={{ borderBottom: 0 }}>{row.description}</TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </TableContainer>
        </Box>
      </DialogContent>
      <DialogActions>
        <Button
          color="secondary"
          variant="contained"
          data-testid="cancel-button"
          onClick={hideModal}
          sx={{ fontWeight: 'bold' }}
        >
          Close
        </Button>
      </DialogActions>
    </Dialog>
  );
};

export default HelpModal;
