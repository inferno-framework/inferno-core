import React, { FC } from 'react';
import { Chip } from '@mui/material';
import SwapHorizIcon from '@mui/icons-material/SwapHoriz';
import CustomTooltip from '~/components/_common/CustomTooltip';

import useStyles from './styles';

const TesterInitiatedExchangeBadge: FC = () => {
  const { classes } = useStyles();

  return (
    <CustomTooltip title="The tester will be asked to trigger requests to Inferno from within the tested system.">
      <Chip
        icon={<SwapHorizIcon />}
        label="Tester-Initiated Exchange"
        size="small"
        className={classes.testerInitiatedExchangeChip}
      />
    </CustomTooltip>
  );
};

export default TesterInitiatedExchangeBadge;
