import React, { FC, useMemo } from 'react';
import { Box, Card, Divider, Typography } from '@mui/material';
import Markdown from 'react-markdown';
import remarkGfm from 'remark-gfm';
import { TestGroup, RunnableType, TestSuite, isTestGroup } from '~/models/testSuiteModels';
import {
  shouldShowDescription,
  shouldShowRequirementsButton,
} from '~/components/TestSuite/TestSuiteUtilities';
import InputOutputList from '~/components/TestSuite/TestSuiteDetails/TestListItem/InputOutputList';
import RequirementsModalButton from '~/components/TestSuite/Requirements/RequirementsModalButton';
import ResultIcon from '~/components/TestSuite/TestSuiteDetails/ResultIcon';
import TestRunButton from '~/components/TestSuite/TestRunButton/TestRunButton';
import { useTestSessionStore } from '~/store/testSession';
import useStyles from './styles';
import SimulationVerificationBadge from '~/components/TestSuite/TestSuiteDetails/TestListItem/SimulationVerificationBadge';
import AttestationBadge from '~/components/TestSuite/TestSuiteDetails/TestListItem/AttestationBadge';
import VisualInspectionBadge from '~/components/TestSuite/TestSuiteDetails/TestListItem/VisualInspectionBadge';
import TesterInitiatedExchangeBadge from '~/components/TestSuite/TestSuiteDetails/TestListItem/TesterInitiatedExchangeBadge';

interface TestGroupCardProps {
  children: React.ReactNode;
  runnable: TestSuite | TestGroup;
  runTests?: (runnableType: RunnableType, runnableId: string) => void;
  view: 'report' | 'run';
}

const TestGroupCard: FC<TestGroupCardProps> = ({ children, runnable, runTests, view }) => {
  const { classes } = useStyles();
  const readOnly = useTestSessionStore((state) => state.readOnly);

  const buttonText = `${readOnly ? 'View' : 'Run'}${runnable.run_as_group ? '' : ' All'}${readOnly ? ' Inputs' : ' Tests'}`;

  // render markdown once on mount - it's too slow with re-rendering
  const description = useMemo(() => {
    return runnable.description ? (
      <Markdown remarkPlugins={[remarkGfm]}>{runnable.description}</Markdown>
    ) : undefined;
  }, [runnable.description]);

  const runnableType = 'tests' in runnable ? RunnableType.TestGroup : RunnableType.TestSuite;

  const renderHeader = () => {
    return (
      <Box className={classes.testGroupCardHeader}>
        {runnable.result && <ResultIcon result={runnable.result} isRunning={runnable.is_running} />}
        <span className={classes.testGroupCardHeaderText}>
          <Typography className={classes.currentItem} component="div">
            {'short_id' in runnable && (
              <Typography className={classes.shortId}>{`${runnable.short_id} `}</Typography>
            )}
            {runnable.title}
            {isTestGroup(runnable) && runnable.is_simulation_verification && (
              <SimulationVerificationBadge />
            )}
            {isTestGroup(runnable) && runnable.is_attestation && <AttestationBadge />}
            {isTestGroup(runnable) && runnable.is_visual_inspection && <VisualInspectionBadge />}
            {isTestGroup(runnable) && runnable.is_tester_initiated_exchange && (
              <TesterInitiatedExchangeBadge />
            )}
          </Typography>
        </span>
        <span className={classes.testGroupCardHeaderButton}>
          {view === 'run' && runTests && (
            <TestRunButton
              buttonText={buttonText}
              runnable={runnable}
              runnableType={runnableType}
              runTests={runTests}
            />
          )}
        </span>
      </Box>
    );
  };

  const renderDescription = () => {
    const showDescription = shouldShowDescription(runnable, description);
    const showRequirementsButton = shouldShowRequirementsButton(runnable);
    if (showDescription || showRequirementsButton) {
      return (
        <>
          {showDescription && (
            <Box mx={2.5} overflow="auto">
              {description}
            </Box>
          )}
          {showRequirementsButton && <RequirementsModalButton runnable={runnable} />}
          <Divider />
        </>
      );
    }
  };

  const renderInputOutputs = () => {
    if ((runnable as TestGroup).user_runnable && runnable.result && runnable.run_as_group) {
      return <InputOutputList headerName="Input" values={runnable.result?.inputs || []} />;
    }
  };

  return (
    <Card variant="outlined">
      {renderHeader()}
      <Divider />
      {view === 'run' && renderDescription()}
      {view === 'report' && renderInputOutputs()}
      <Box>{children}</Box>
    </Card>
  );
};

export default TestGroupCard;
