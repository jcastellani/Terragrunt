{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Action": ${jsonencode(actions)},
      "Effect": "${effect}",
      "Resource": ${jsonencode(resources)}
    }
  ]
}
