import React, { FC } from 'react';
import { Chip } from '@mui/material';
import VisibilityIcon from '@mui/icons-material/Visibility';
import CustomTooltip from '~/components/_common/CustomTooltip';

import useStyles from './styles';

const VisualInspectionBadge: FC = () => {
  const { classes } = useStyles();

  return (
    <CustomTooltip title="Inferno cannot independently verify this behavior. The tester will be asked to visually inspect and confirm it.">
      <Chip
        icon={<VisibilityIcon />}
        label="Visual Inspection"
        size="small"
        className={classes.testerVerificationChip}
      />
    </CustomTooltip>
  );
};

export default VisualInspectionBadge;
